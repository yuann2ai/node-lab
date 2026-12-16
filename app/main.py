"""Private GPU worker PoC.

127.0.0.1에만 바인딩하고, 외부(내 다른 기기)에서는 `tailscale serve`로만 접근한다.
추가 방어로 GPU_API_TOKEN 이 설정되어 있으면 Bearer 토큰을 요구한다.
"""
import os
import secrets
import time

import torch
from fastapi import Depends, FastAPI, Header, HTTPException, Query

API_TOKEN = os.environ.get("GPU_API_TOKEN", "")
NODE_NAME = os.environ.get("NODE_NAME", "unknown")
MAX_MATRIX = 8192  # 8GB VRAM 기준 안전선 (float32 8192^2 * 3 ≈ 0.8GB)

app = FastAPI(title="Private Remote GPU Server")


def require_token(authorization: str = Header(default="")) -> None:
    if not API_TOKEN:
        return
    expected = f"Bearer {API_TOKEN}"
    if not secrets.compare_digest(authorization, expected):
        raise HTTPException(status_code=401, detail="unauthorized")


@app.get("/")
def health_check():
    return {"status": "online", "mode": "Zero-Trust Private Worker", "node": NODE_NAME}


@app.get("/gpu-status", dependencies=[Depends(require_token)])
def gpu_status():
    ok = torch.cuda.is_available()
    info = {
        "node": NODE_NAME,
        "torch": torch.__version__,
        "cuda_build": torch.version.cuda,
        "cuda_available": ok,
        "device_count": torch.cuda.device_count(),
    }
    if ok:
        free, total = torch.cuda.mem_get_info(0)
        info.update(
            device_name=torch.cuda.get_device_name(0),
            capability=".".join(map(str, torch.cuda.get_device_capability(0))),
            memory_free_mb=round(free / 1024**2),
            memory_total_mb=round(total / 1024**2),
        )
    return info


@app.post("/compute-sample", dependencies=[Depends(require_token)])
def compute_sample(matrix_size: int = Query(4096, ge=1, le=MAX_MATRIX)):
    if not torch.cuda.is_available():
        raise HTTPException(status_code=503, detail="GPU unavailable")
    x = torch.randn(matrix_size, matrix_size, device="cuda")
    torch.matmul(x, x)  # warm-up
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    y = torch.matmul(x, x)
    torch.cuda.synchronize()
    elapsed = time.perf_counter() - t0
    tflops = 2 * matrix_size**3 / elapsed / 1e12
    shape = list(y.shape)
    del x, y
    torch.cuda.empty_cache()
    return {
        "node": NODE_NAME,
        "operation": "matmul fp32",
        "matrix_size": matrix_size,
        "result_shape": shape,
        "elapsed_ms": round(elapsed * 1000, 2),
        "tflops": round(tflops, 2),
    }
