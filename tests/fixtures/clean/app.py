from flask import Flask
app = Flask(__name__)  # keep local state out of the module (must not look like a browser credential store)

@app.get("/")
def hi():
    return "hello from a clean fixture"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
