# Docker Day 3: Building a Custom Nginx Image with a Dockerfile

Goal: package my web page and Nginx config into one image, so it runs with a single command and no `-v` mounts.

## Environment
- Ubuntu VM with Docker (docker.io, legacy builder)
- Repo: `/linux-refresh`
- Build folder: `docker/app/`

## Project layout
```
docker/app/
├── Dockerfile
├── default.conf
└── www/
    └── index.html
```
Run every `docker build` from `docker/app/`, the folder that holds the Dockerfile.

## The Dockerfile
```dockerfile
FROM nginx:alpine
COPY default.conf /etc/nginx/conf.d/default.conf
COPY www/ /usr/share/nginx/html/
EXPOSE 80
```

| Instruction | What it does |
|---|---|
| `FROM nginx:alpine` | Starts from the small Alpine-based Nginx image |
| `COPY default.conf ...` | Replaces the stock server config with mine |
| `COPY www/ ...` | Copies the contents of `www/` into the Nginx web root |
| `EXPOSE 80` | Documents the container port. It does not publish it, `-p` does that |

The base image already defines the `CMD` that starts Nginx, so none is needed.

`docker/app/default.conf`:
```nginx
server {
    listen 80;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;
    add_header X-Lab "docker-test";
}
```

## Build and run
```bash
cd /linux-refresh/docker/app
docker build -t mysite:1.0 .
docker run -d -p 8080:80 --name web mysite:1.0
curl -i localhost:8080
```
- The page and the `X-Lab: docker-test` header come from inside the image.
- `docker inspect web | grep -A 5 Mounts` shows no mounts, so nothing is read from the VM.

## Layers and build cache
```bash
docker history mysite:1.0
echo "Version 2" > www/index.html
docker build -t mysite:1.1 .
docker run -d -p 8081:80 --name web2 mysite:1.1
```
- Each instruction creates a layer. Unchanged steps show `Using cache`, and only the changed step and the ones after it rebuild.
- Put rarely changing steps first and frequently changing ones last, so rebuilds stay fast.
- Port 8080 (image 1.0) still shows the old page while 8081 (image 1.1) shows the new one. An image is a fixed snapshot, unlike a bind mount, which is a live link.

## Image size
`nginx:alpine` is much smaller than the Debian-based `nginx` image. Smaller images pull faster, take less space and have less to patch.

## Break-fix log

| # | Symptom | Diagnosis | Root cause | Fix |
|---|---------|-----------|------------|-----|
| 1 | `COPY failed: ... stat www/: file does not exist` | `pwd`, `ls -R` | Built from inside `www/`, so the build context was `www/` and had no `www` folder | `cd` to `docker/app` and rebuild |
| 2 | `COPY failed: ... stat linux-refresh/docker/default.conf` | Read the failing `Step 2/4` line | The `COPY` source was written as a path from the VM root. `COPY` paths are relative to the build context | Use plain relative names: `COPY default.conf ...` |
| 3 | `Dockerfile` and `default.conf` were created inside `www/` | `ls`, `pwd` | Files were created in the wrong folder, so the context was one level too deep | `mv Dockerfile default.conf ..` and build from `docker/app` |
| 4 | Container `web3` shows `Exited (1)` and no port mapping in `docker ps -a` | `docker ps -a`, `docker logs web3` | A broken `default.conf` was baked into image `mysite:1.2`. The build passed, but Nginx refused to start | Fix `default.conf`, rebuild as a new tag, remove the failed container and run again |
| 5 | `DEPRECATED: The legacy builder` warning | Read the message | `docker.io` ships the legacy builder. It is a warning, not an error | Optional: install `docker-buildx` to use BuildKit |

## Troubleshooting checklist for images and containers
1. `pwd` and `ls -R` before every `docker build`. Most `COPY` errors are a wrong folder.
2. `docker ps -a` shows stopped containers. `Exited` means read `docker logs <name>`.
3. `docker run --rm <image> nginx -t` tests the config baked into an image without leaving a container.
4. `docker exec <name> ls -R /usr/share/nginx/html` shows what the web root really contains.
5. `docker history <image>` and `docker inspect <name>` show layers and mounts.

## Container status quick reference
| Status | Meaning | First command |
|---|---|---|
| `Up` with ports shown | Running and published | `curl -i localhost:<port>` |
| `Up` but wrong or empty response | App or mapping problem | `docker port`, check `listen` and `root` |
| `Exited (1)` | The main process crashed | `docker logs <name>` |
| Not in `docker ps` at all | Stopped, so look at `-a` | `docker ps -a` |

## Key takeaways
- A successful build does not mean a working image. Docker copies the config without testing it, so a typo shows up only when the container starts.
- `COPY` sources are always relative to the build context (the folder given at the end of `docker build`), and cannot reach outside it.
- `COPY www/ /dest/` copies the contents of `www/`, not the folder itself.
- A new tag per change (`1.0`, `1.1`, `1.2`) keeps earlier images available for comparison and rollback.
- Image vs container: the image is the build output, a container is a running instance of it.
- `COPY` bakes files into the image. A bind mount links to the host live. Use `COPY` for something others should run, a bind mount for fast editing while developing.

## Clean up
```bash
docker rm -f web web2 web3
docker images
```

Next: Day 4, Docker networks and Compose with two services.
