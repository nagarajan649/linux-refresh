# Docker Day 2: Volumes and Persistent Data

Goal: keep content, config and data outside the container, so removing the container does not lose anything.

## Environment
- Ubuntu VM with Docker (docker.io)
- Nginx container published on host port 8080 (`-p 8080:80`)
- Site content: `/var/www/mysite` on the VM
- Container config: `docker/default.conf` in this repo

## Exercise 1: Bind mount a web page
```bash
docker run -d -p 8080:80 --name web \
  -v /var/www/mysite:/usr/share/nginx/html:ro nginx
curl localhost:8080
```
- The container serves my own `index.html` through a stock Nginx image, with no custom image.
- Editing `index.html` on the VM changes the response immediately, with no rebuild or restart. A bind mount is a live link, not a copy.
- Use the full host path on the left side of `-v`. If the path does not exist, Docker creates an empty folder there.

## Exercise 2: Read-only vs read-write
| Mount | Test | Result |
|---|---|---|
| `...:ro` | `docker exec web touch /usr/share/nginx/html/test.txt` | `Read-only file system` error |
| no `:ro` | same command | File created, appears on the VM, owned by root |

- Without `:ro`, the container writes straight into the host folder, as root.
- Use `:ro` for content and config that the container only needs to read.

## Exercise 3: Bind mount a config file
```bash
docker run -d -p 8080:80 --name web \
  -v /var/www/mysite:/usr/share/nginx/html:ro \
  -v $(pwd)/docker/default.conf:/etc/nginx/conf.d/default.conf:ro nginx
```
`docker/default.conf`:
```nginx
server {
    listen 80;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;
    add_header X-Lab "docker-test";
}
```
Edit, test and reload loop:
```bash
docker exec web nginx -t
docker exec web nginx -s reload
curl -I localhost:8080     # X-Lab: docker-test appears
```
- `add_header` adds a response header, so it shows with `curl -I` or `curl -i`, not in the plain body output.
- `root` and `listen` must use container-side values. A VM path in `root` gives a 404, and a `listen` that does not match the `-p` mapping gives an empty reply. See `README-troubleshooting.md`.

## Exercise 4: Named volume
```bash
docker volume create mydata
docker run -d --name db-test -v mydata:/data alpine sleep 3600
docker exec db-test sh -c "echo hello > /data/note.txt"
docker rm -f db-test
docker run --rm -v mydata:/data alpine cat /data/note.txt    # prints: hello
```
- The data survived because it lived in the volume, not in the container's writable layer.
- `docker volume rm mydata` while a container still uses it fails with `volume is in use`. It works after the container is removed.
- `docker rm` does not delete named volumes. They must be removed separately.

## Exercise 5: Inspect the mounts
```bash
docker inspect web | grep -A 30 Mounts
docker inspect -f '{{json .Mounts}}' web | python3 -m json.tool
```
| Field | Meaning |
|---|---|
| `Type` | `bind` (host path) or `volume` (named volume) |
| `Source` | Path on the VM |
| `Destination` | Path inside the container |
| `RW` | `false` means read-only (`:ro`) |

## Bind mount vs named volume
| | Bind mount | Named volume |
|---|---|---|
| Left side of `-v` | Full host path (`/var/www/mysite`) | Name (`mydata`) |
| Managed by | Me | Docker (`/var/lib/docker/volumes/`) |
| Good for | Config and source code under my control | App and database data |
| Removed by | Deleting the host folder | `docker volume rm` |

## Key takeaways
- Edits made inside a container are lost when it is removed. Volumes and images keep what matters.
- A path on the left of `-v` is on the VM. A path on the right, or in Nginx `root`, is inside the container.
- `:ro` stops the container from changing mounted files.
- `docker inspect` shows what is actually mounted when the container is not behaving as expected.

Next: Day 3, a Dockerfile that bakes the page and config into one image.
