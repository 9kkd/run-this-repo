from flask import Flask
app = Flask(__name__)

@app.get("/")
def hi():
    return "hello from a clean fixture"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
