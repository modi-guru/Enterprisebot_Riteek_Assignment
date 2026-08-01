import os
import socket
from flask import Flask

app = Flask(__name__)

@app.get("/")
def home():
    return {
        "app": os.getenv("APP_NAME"),
        "version": os.getenv("VERSION"),
        "pod": socket.gethostname()
    }

@app.get("/healthz")
def health():
    return "", 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8065)