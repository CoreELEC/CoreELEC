// SPDX-License-Identifier: GPL-2.0-only
// One worker owns all SDK contexts. Inputs and outputs are contiguous NHWC.
#include <algorithm>
#include <array>
#include <cmath>
#include <dlfcn.h>
#include <cstdio>
#include <memory>
#include <string>
#include <vector>
#include <nn_sdk.h>

namespace {

struct Network
{
  const int W,H,N;
  explicit Network(int w):W(w),H(w/2),N(W*H){}
  // This SDK binary has no SONAME. Resolve it by its installed path.
  void* sdk=dlopen("/usr/lib/libnnsdk.so",RTLD_NOW|RTLD_LOCAL);
  template<class F> F symbol(const char* name)
  {
    return sdk?reinterpret_cast<F>(dlsym(sdk,name)):nullptr;
  }
  decltype(&aml_module_create) create=symbol<decltype(create)>("aml_module_create");
  decltype(&aml_module_destroy) destroy=symbol<decltype(destroy)>("aml_module_destroy");
  decltype(&aml_module_input_set) set=symbol<decltype(set)>("aml_module_input_set");
  decltype(&aml_module_output_get) get=symbol<decltype(get)>("aml_module_output_get");
  std::string paths[4];
  void* ctx[4]{};
  std::vector<float> input=std::vector<float>(N*12);
  std::vector<float> state=std::vector<float>(N*5);
  std::vector<float> delta=std::vector<float>(N*5);
  ~Network()
  {
    for(auto c:ctx)if(c)destroy(c);
    if(sdk)dlclose(sdk);
  }
};

template<int C>
void sample(const float* a,int w,int h,float x,float y,float* out)
{
  x=std::clamp(x,0.f,float(w-1));y=std::clamp(y,0.f,float(h-1));
  int i=int(x),j=int(y),r=std::min(w-1,i+1),b=std::min(h-1,j+1);
  x-=i;y-=j;
  for(int c=0;c<C;c++)
    out[c]=(1-y)*((1-x)*a[(j*w+i)*C+c]+x*a[(j*w+r)*C+c])
              +y*((1-x)*a[(b*w+i)*C+c]+x*a[(b*w+r)*C+c]);
}

int run(Network& net,const float* a,const float* b,float* result,float phase)
{
  const int W=net.W,H=net.H;
  std::fill(net.state.begin(),net.state.end(),0.f);
  for(int stage=0;stage<4;stage++)
  {
    const int s=8>>stage,w=W/s,h=H/s,channels=stage?12:7;
    for(int y=0;y<h;y++)for(int x=0;x<w;x++)
    {
      float* v=&net.input[(y*w+x)*channels];
      if(stage==3)
      {
        const float* f=&net.state[(y*W+x)*5];
        sample<3>(a,W,H,x+f[0],y+f[1],v);
        sample<3>(b,W,H,x+f[2],y+f[3],v+3);
        v[6]=phase;
        v[7]=f[4];
        std::copy_n(f,4,v+8);
        continue;
      }
      std::fill_n(v,channels,0.f);
      constexpr int count=4;
      for(int k=0;k<count;k++)
      {
        const int i=x*s+(s-1)/2+(k&1),j=y*s+(s-1)/2+(k>>1);
        const float* f=&net.state[(j*W+i)*5];
        float rgb[6];
        sample<3>(a,W,H,i+f[0],j+f[1],rgb);
        sample<3>(b,W,H,i+f[2],j+f[3],rgb+3);
        for(int c=0;c<6;c++)v[c]+=rgb[c]/count;
        if(stage)
        {
          v[7]+=f[4]/count;
          for(int c=0;c<4;c++)v[8+c]+=f[c]/(s*count);
        }
      }
      v[6]=phase;
    }
    nn_input in{};
    in.typeSize=sizeof(in);
    in.input_type=TENSOR_RAW_DATA;
    in.input=reinterpret_cast<unsigned char*>(net.input.data());
    in.size=w*h*channels*sizeof(float);
    if(net.set(net.ctx[stage],&in))return 10+stage;
    aml_output_config_t out{};
    out.typeSize=sizeof(out);
    out.order=AML_OUTPUT_ORDER_NHWC;
    out.format=AML_OUTDATA_FLOAT32;
    auto* r=static_cast<nn_output*>(net.get(net.ctx[stage],out));
    if(!r || r->num!=1 || !r->out[0].buf || r->out[0].size!=size_t(w*h*6)*sizeof(float))
      return 20+stage;
    auto* raw=reinterpret_cast<const float*>(r->out[0].buf);
    for(int y=0;y<h;y++)for(int x=0;x<w;x++)
    {
      const int base=((y/2)*(w/2)+x/2)*24+2*(y%2)+x%2;
      for(int c=0;c<5;c++)
      {
        float value=raw[base+c*4];
        if(!std::isfinite(value) || std::abs(value)>512.f)return 30+stage;
        if(stage==3)net.state[(y*W+x)*5+c]+=value;
        else net.delta[(y*w+x)*5+c]=value;
      }
      // The final residual is already at full resolution. Fuse the
      // pixel shuffle, accumulation and output without resampling.
      if(stage==3)
      {
        const float* f=&net.state[(y*W+x)*5];
        float* p=result+(y*2*W+x)*4;
        std::copy_n(f,4,p);
        std::fill_n(p+4*W,4,1.f/(1.f+std::exp(-f[4])));
      }
    }
    if(stage==3)break;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++)
    {
      float d[5];
      sample<5>(net.delta.data(),w,h,(x+.5f)/s-.5f,(y+.5f)/s-.5f,d);
      float* f=&net.state[(y*W+x)*5];
      for(int c=0;c<5;c++)f[c]+=d[c]*(c<4?s:1);
    }
  }
  return 0;
}
}

extern "C" void* am9_create_v2(const char* root,int width)
{
  if(width!=128 && width!=192 && width!=256)return nullptr;
  auto net=std::make_unique<Network>(width);
  if(!net->create || !net->destroy || !net->set || !net->get)return nullptr;
  for(int i=0;i<4;i++)
  {
    net->paths[i]=std::string(root)+(width==256?"/ultimate/if":width==192?"/hd/if":"/if")+std::to_string(i)+".adla";
    aml_config cfg{};
    cfg.typeSize=sizeof(cfg);
    cfg.nbgType=NN_ADLA_FILE;
    cfg.modelType=ADLA_LOADABLE;
    cfg.path=net->paths[i].c_str();
    net->ctx[i]=net->create(&cfg);
    if(!net->ctx[i])return nullptr;
  }
  return net.release();
}
extern "C" void am9_destroy(void* p){delete static_cast<Network*>(p);}
extern "C" int am9_infer_at(void* p,const float* rgb,float* result,float phase)
{
  auto& net=*static_cast<Network*>(p);
  return run(net,rgb,rgb+net.N*3,result,phase);
}
