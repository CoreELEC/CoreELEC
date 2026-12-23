# SPDX-License-Identifier: GPL-2.0-only
"""Export the four IFBlocks of ncnn RIFE v4.6, to rebuild the ADLA models.

Run in an empty directory with the path of flownet.bin (package am9rife).
The default size is 128x64, --hd selects 192x96 and --ultimate 256x128.
Needs NumPy 1.26.4, ONNX 1.17 and ONNX Runtime 1.21.1.

Then convert each block i with adla_convert 3.1.7.4 from khadas/vim4_npu_sdk
0f7fd283983a623c2b4f3ae1f3135bbb85d24fc0, with s=8>>i and c=7 for the first
block, 12 for the others:

  adla_convert --model-type onnx --model if$i.onnx --inputs features \\
    --input-shapes $c,$((H/s)),$((W/s)) --dtypes float32 --outputs delta \\
    --quantize-dtype int8 --source-file cal$i.txt --batch-size 1 \\
    --target-platform PRODUCT_PID0XA005 --outdir out$i
"""
import hashlib
from pathlib import Path
import sys
import numpy as np
import onnx
from onnx import helper as h, numpy_helper as nh
import onnxruntime as ort

weights = Path(sys.argv[1])
if hashlib.sha256(weights.read_bytes()).hexdigest() != 'f334ed2260149ce0188a6dcf049844e8b0cdd912e01cbcfb63553157d2508958':
    raise ValueError('Expected flownet.bin of RIFE v4.6')
f = weights.open('rb')
W, H = (256, 128) if "--ultimate" in sys.argv else (192, 96) if "--hd" in sys.argv else (128, 64)


def export(stage, channels, s):
    inputs = 12 if stage else 7
    nodes, params = [], []
    x = 'features'
    for j in range(11):
        k = 4 if j == 10 else 3
        ci = inputs if j == 0 else channels//2 if j == 1 else channels
        co = channels//2 if j == 0 else 24 if j == 10 else channels
        if f.read(4) != bytes.fromhex('476b3001'):
            raise ValueError('Unexpected layer')
        w = np.fromfile(f, '<f2', ci*co*k*k).astype('f').reshape(co, ci, k, k)
        if j == 10:
            w = w.transpose(1, 0, 2, 3)
        b = np.fromfile(f, '<f4', co)
        params.extend([nh.from_array(w, f'w{j}'), nh.from_array(b, f'b{j}')])
        stride = 1 if 2 <= j < 10 else 2
        y = 'delta' if j == 10 else f'conv{j}'
        nodes.append(h.make_node('ConvTranspose' if j == 10 else 'Conv',
                                 [x, f'w{j}', f'b{j}'], [y], kernel_shape=[k,k],
                                 pads=[1]*4, strides=[stride]*2))
        if j == 10:
            break
        if j >= 2:
            nodes.append(h.make_node('Add', [x,y], [f'add{j}']))
            y = f'add{j}'
        x = f'act{j}'
        nodes.append(h.make_node('LeakyRelu', [y], [x], alpha=0.2))
    graph = h.make_graph(nodes, f'ifblock{stage}',
                         [h.make_tensor_value_info('features', 1, [1,inputs,H//s,W//s])],
                         [h.make_tensor_value_info('delta', 1, [1,24,H//s//2,W//s//2])], params)
    model = h.make_model(graph, opset_imports=[h.make_opsetid('',11)], ir_version=7)
    onnx.checker.check_model(model)
    path = f'if{stage}.onnx'
    onnx.save(model, path)
    opt = ort.SessionOptions()
    opt.intra_op_num_threads = 1
    return ort.InferenceSession(path, opt, providers=['CPUExecutionProvider'])


def sample(a,x,y):
    x, y = x.clip(0,a.shape[1]-1), y.clip(0,a.shape[0]-1)
    i, j = x.astype(int), y.astype(int)
    u, v = (x-i)[...,None], (y-j)[...,None]
    r, b = (i+1).clip(max=a.shape[1]-1), (j+1).clip(max=a.shape[0]-1)
    return (a[j,i]*(1-u)+a[j,r]*u)*(1-v)+(a[b,i]*(1-u)+a[b,r]*u)*v


# Calibrate each block on the preceding float blocks' actual flow and mask.
rng = np.random.default_rng(42)
Y,X = np.mgrid[:H,:W]
scales = [8,4,2,1]
nets = [export(i,c,s) for i,(c,s) in enumerate(zip([192,128,96,64],scales))]
if f.read(1):
    raise ValueError('Trailing weights')
for n in range(24):
    a = rng.random((H,W,3))
    if n%3:
        a = sample(a,X//4,Y//4)
    if n%4:
        a[:] = a.mean(axis=2,keepdims=True)
    b = sample(a,X-(n%11-5)*2,Y-(n%7-3))
    state = np.zeros((H,W,5))
    for i,s in enumerate(scales):
        data = np.dstack((sample(a,X+state[:,:,0],Y+state[:,:,1]),
                          sample(b,X+state[:,:,2],Y+state[:,:,3]),np.full((H,W),.5)))
        if i:
            data = np.dstack((data,state[:,:,4],state[:,:,:4]/s))
        inp = sample(data,(X[::s,::s]+(s-1)/2),(Y[::s,::s]+(s-1)/2))
        inp = inp.transpose(2,0,1)[None].astype('f')
        name = f'stage{i}-{n}.npy'
        np.save(name,inp)
        with open(f'cal{i}.txt','w' if n==0 else 'a') as listing:
            print(Path(name).resolve(),file=listing)
        raw = nets[i].run(None,{'features':inp})[0]
        delta = raw.reshape(6,2,2,H//s//2,W//s//2).transpose(3,1,4,2,0).reshape(H//s,W//s,6)
        state += sample(delta[:,:,:5],(X+.5)/s-.5,(Y+.5)/s-.5)*[s,s,s,s,1]
    assert np.isfinite(state).all()
