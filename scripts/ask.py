"""Ask the deployed agent one question, without the caller.

Run: uv run --with httpx --with azure-identity --with python-dotenv scripts/ask.py "What is ETRD trading at?"
"""
import os
import sys
import time

import httpx
from azure.identity import DefaultAzureCredential
from dotenv import load_dotenv

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))
if len(sys.argv) != 2:
    sys.exit(__doc__)
url = (os.environ["AZURE_AI_PROJECT_ENDPOINT"].rstrip("/")
       + "/agents/stock-advisor/endpoint/protocols/openai/responses?api-version=v1")
token = DefaultAzureCredential().get_token("https://ai.azure.com/.default").token
start = time.time()
r = httpx.post(url, headers={"Authorization": f"Bearer {token}"}, json={"input": sys.argv[1], "store": False}, timeout=120)
body = r.json() if "json" in r.headers.get("content-type", "") else {}
text = body.get("output_text") or " ".join(
    c.get("text", "") for o in body.get("output") or [] for c in o.get("content") or [] if isinstance(c, dict))
print(f"http: {r.status_code}  status: {body.get('status')}  seconds: {time.time() - start:.1f}")
print(text.strip() or body.get("error") or r.text[:300])
sys.exit(0 if body.get("status") == "completed" else 1)
