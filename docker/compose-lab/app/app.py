import socket
from flask import Flask

app = Flask(__name__)

@app.route("/")
def home():
    return f"Hello from Flask! Container: {socket.gethostname()}\n"

@app.route("/health")
def health():
    return "ok\n"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001)
