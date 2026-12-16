"""Fixture: needs Postgres and Redis, configured only through environment variables."""
import os, socket
import psycopg, redis

with psycopg.connect(os.environ["DATABASE_URL"]) as db:
    db.execute("CREATE TABLE visits (who text)")
    db.execute("INSERT INTO visits VALUES ('run-this-repo')")
    print("postgres:", db.execute("SELECT who FROM visits").fetchone()[0])

r = redis.from_url(os.environ["REDIS_URL"])
r.set("hello", "sandbox")
print("redis:", r.get("hello").decode())

try:
    socket.create_connection(("pypi.org", 443), 3); print("internet: reachable")
except OSError:
    print("internet: blocked")
