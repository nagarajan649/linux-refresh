# Docker Day 4: Networks and Compose (Nginx reverse proxy in front of Flask)

Goal: run two containers together with one command. Nginx is the only public entry point and forwards requests to a Flask app over a private Docker network.

## Environment
- Ubuntu VM with Docker and the Compose plugin (`docker compose`)
- Project folder: `/linux-refresh/docker/compose-lab`
- Public port: 8085 on the VM

## Layout
```
compose-lab/
├── docker-compose.yml
├── app/
│   ├── Dockerfile
│   ├── app.py
│   └── requirements.txt
└── nginx/
    └── default.conf
```
- The `Dockerfile` sits with the files it copies (`app/`) because it builds one image.
- `docker-compose.yml` sits at the top because it describes the whole stack and points to both folders.

## Files

`app/app.py`
```python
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
    app.run(host="0.0.0.0", port=5000)
```

`app/requirements.txt`
```
flask==3.0.3
```

`app/Dockerfile`
```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
EXPOSE 5000
CMD ["python", "app.py"]
```
Dependencies are copied and installed before `app.py`, so code edits don't re-run `pip install` (layer cache).

`nginx/default.conf`
```nginx
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://flask:5000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

`docker-compose.yml`
```yaml
services:
  flask:
    build: ./app

  nginx:
    image: nginx:alpine
    ports:
      - "8085:80"
    volumes:
      - ./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro
    depends_on:
      - flask
```

## Run and test
```bash
cd /linux-refresh/docker/compose-lab
docker compose up -d --build
docker compose ps
curl -i localhost:8085
curl localhost:8085/health
docker compose logs
docker compose down
```
Expected: `200 OK` from Nginx with `Hello from Flask! Container: <id>`, and `ok` from `/health`.

## How the request flows
```
curl localhost:8085
  -> VM port 8085 (published by Nginx, "8085:80")
  -> Nginx container, port 80
  -> proxy_pass http://flask:5000   (private Compose network)
  -> Flask container, port 5000
```

| Hop | Port | Defined in |
|---|---|---|
| Client to Nginx | 8085 on the VM, mapped to 80 | `ports: "8085:80"` |
| Nginx to Flask | 5000 between containers | `proxy_pass` and `app.run(port=5000)` |

- Nginx finds Flask by the service name `flask`. Compose's built-in DNS resolves it, and container IPs can change.
- Flask has no `ports:` entry, so it is reachable only through Nginx. In a reverse-proxy design only one container is exposed.
- `EXPOSE` is documentation only. Publishing is done by `ports:`.

## Break-fix log

| # | Symptom | Diagnosis | Root cause | Fix |
|---|---------|-----------|------------|-----|
| 1 | `docker compose ps` gives `no configuration file provided: not found` | `pwd`, `ls` | Ran it from `/linux-refresh`, but the Compose file is in `docker/compose-lab`. Compose only looks in the current folder | `cd` into the Compose folder, or use `docker compose -f <path> ...` |
| 2 | `docker compose up` seems stuck, with `w Enable Watch` at the bottom | Read the last log lines | Foreground mode streams logs and never returns. Nothing was wrong | Test from a second terminal, or use `up -d` |
| 3 | `curl: (6) Could not resolve host: locahost` | Re-read the command | Typo in the hostname (`locahost`). The request never left the VM | Use `localhost` |
| 4 | 502 after changing the port to 5001 in `app.py` | `docker compose logs flask`, `logs nginx`, `grep proxy_pass` | The proxy still pointed to 5000 while Flask listened on 5001 (`connection refused` in the Nginx log) | Make `app.py` and `proxy_pass` agree, then rebuild |
| 5 | Port change in `app.py` has no effect after `docker compose restart flask` | Flask log still shows the old port | `app.py` is baked into the image at build time. `restart` reuses the old image | `docker compose up -d --build` |
| 6 | `curl localhost:5001` gives `Connection reset by peer` | `docker compose logs flask`, compared both sides of the mapping | Mapping `"5001:5000"` while Flask listened on 5001. The host port was published but nothing listened on the container port | The right side of `HOST:CONTAINER` must match the port the app really uses |
| 7 | `curl localhost:5001` gives `(7) Failed to connect` | `docker compose ps`, `docker port` | Host port 5001 was no longer published, so the VM had nothing listening | Publish the port, or use the one that is published |
| 8 | 502 with a healthy Flask log when `app.run` uses `host="127.0.0.1"` | `docker compose logs flask` shows only `Running on http://127.0.0.1:5000`; Nginx log shows `connection refused` | Flask bound to its own container loopback, so other containers could not connect | Bind to `0.0.0.0` and rebuild |

## curl errors, compared
| Error | Meaning |
|---|---|
| `(6) Could not resolve host` | Wrong hostname or DNS failure. The request never left the machine |
| `(7) Failed to connect` | The host is reachable, but nothing is published or listening on that port |
| `(52) Empty reply from server` / `(56) Connection reset by peer` | The port is published, but nothing answers behind it (wrong container port) |
| `502 Bad Gateway` | Nginx is up, but the upstream it forwards to is not answering |
| `404 Not Found` | The server answered but has no such page or file |

## Debugging order for the stack
1. `docker compose ps` shows whether each service is `running` or `exited`.
2. `docker compose logs nginx flask` and read the exact error line.
3. Test the hop directly: `docker compose exec nginx sh -c "wget -qO- http://flask:5000"`. If this works, Nginx's config is the issue. If it fails, look at Flask.
4. Check that the port matches in three places: `app.py`, `proxy_pass`, and the right side of any `ports:` mapping.
5. After code changes, rebuild with `--build`. After Nginx config changes, `docker compose restart nginx`.

## Handy commands
```bash
docker compose up -d --build        # build and start in the background
docker compose ps                   # service status and ports
docker compose logs -f flask        # follow one service's logs
docker compose exec nginx sh        # shell into a service
docker compose restart nginx        # re-read the mounted config
docker compose stop flask           # stop one service (Nginx then returns 502)
docker compose down                 # remove containers and the network
docker network ls                   # list networks
docker network inspect compose-lab_default
```

## Key takeaways
- Containers on the same Compose network reach each other by service name and by the port the app listens on. No `ports:` entry is needed for that.
- `ports:` only exposes a container to the VM, so publish only what outside users need (Nginx).
- A container must bind to `0.0.0.0` to accept traffic from other containers. `127.0.0.1` only works inside the same container.
- `restart` reuses the same image. Changes to code that was copied into the image need `up -d --build`.
- A port must match in every place it is used, and the error type tells you which one is wrong.
- 502 means the proxy works but the upstream does not. Check the upstream directly from inside the network to split the problem in half.

Next: Day 5, push the image to Docker Hub and clean up images.
