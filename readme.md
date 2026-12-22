#This is the first linux refresh session
installed ngnix and tested the default web page which works fine
and created custom.conf file and changed the default webpage port to 82 and my custom content to default port 80
in that i had made a mistake my creating myconf file instead of custom.conf file so it displyed my content in 82 port
after sevaral attempts finally found that config file name was the primary mistake in the trouble shoooting

Session2

Run the chaos script in the server installed nginx web server application which throws 403 frobidden error
troubleshooted steps
1. checked the listening port using #ss -ntlp #wether the listen ports are correctly listed as mentioned in conf file
2.checked the status of the nginx service
3.checked the access.log and error.log
4.checked the file and directory permissions of root directory and index.html file and found root directory permission changed 
from 755 to 700 which dosen't allow the index.html to read and display the content
5.after restoring the permission now the web page working fine

Day 2 Docker
Session 1

1.learened installed docker using command (apt install docker.io -y)
docker listing commmand to check active containers is (docker ps) and to list all stat containers use (docker ps -a)
2.whenever you execute docker run command it checks first in the local any requested image is present and if not it will the imag from docker hub
3.learned to portmapping for web server docker image using the cmd(docker run --d -p 8080:80 --name nginx web) and 
if you want to youe the same webserver for differnt use you need to chnage the name and ports of the container (docker run -d -p 8081:81 --name nginx web2)
or you can map the same 80 container port other local ports (docker run -d -p 8081:80 --name nginx web2)
4, if you want to chage the port inside the container use sed -i command to change the port in the webserver config page i.e (sed -i /80/81g /etc/nginx/nginx.conf)
5. to see the logs of the specfic container use (docker logs "container id")
6.to enter into the running container as root user use(docker exec -it web bash) for temp purpose
7.to stop the running container use (docker "container name" stop)
8.to remove the running container use (docker rm "container name") for force remove use (docker rm -f "container name")
9.to list the available images use docker images

Session 2 (local host folder mapping with read-only and read-write permission)
1.new container created with localhost directory mapped with container directory using "docker run -d -p 8080:80 --name web -v "localhost dir path:container/path:ro nginx"
2.the container created with RO(read-only)permission the container can read the file but can do any modify 
3.to create container with RW(read-write) permission just run the command without RO "docker run -d -p 8080:80 --name web -v /path/to/vm/dir:/path/to/container/dir nginx"
4.after creating with RW permission the container can able to modify files such as logs,databases
5.if your create files in container i.e in local dir the file will be created in root user permissions due to the container will be running in root shell

Session 3 (Mapping local html file and config file to the containers file)
1.creating a container and mapping the local index file and config file with ro permission so that so that container file reads the content edited and reflect in the output

      docker run -d -p 8080:80 --name (any container name) -v /local/html/file/path:/container/html/file/path:ro -v /local/configfile/path:/container/config/file/path:ro nginx

2.docker ps && docker ps -a

3.curl localhost:8080

Nginx and Docker Break-Fix Log

Hands-on troubleshooting practice on an Ubuntu VM. Each entry has the symptom, how I diagnosed it, the root cause and the fix.

Environment
Ubuntu VM, Nginx on ports 80 and 82
Docker (docker.io), Nginx container on port 8080
Config and content tracked in this repo (conf.d/, www/, docker/)
Part 1: Nginx on the VM
#	Symptom	Diagnosis	Root cause	Fix
1	Custom page not shown, default Nginx page appears	curl localhost, checked /etc/nginx/conf.d/	index.html was placed in conf.d/, which only holds config files	Moved the page to /var/www/mysite/, added a .conf with root /var/www/mysite;
2	Still the default page after config change, nginx -t OK	nginx -T, ls /etc/nginx/sites-enabled/	The default site in sites-enabled was still handling the port	Disabled the default (removed the symlink) or moved it to its own port
3	Custom page served on 82, not 80	ss -tlnp, curl localhost:80 and :82	Wrong listen ports, and the IPv6 line (listen [::]:80) was left unchanged	Updated both listen lines, one site per port, reloaded
4	403 Forbidden, file looked readable (644)	curl -I, error.log, ls -ld /var/www/mysite	Parent folder was 700, so the www-data worker user could not enter it	chmod 755 /var/www/mysite
5	Port 80 refused, port 82 still worked	ss -tlnp, cat the conf file	listen was changed to 8080	Restored listen 80;, nginx -t, reload

Lessons

nginx -t checks syntax only. It does not prove the right config is serving traffic.
Directories need the execute (x) bit for the worker user. File permissions alone are not enough (namei -l <path> shows every folder in the path).
Debug order: curl -I for the symptom, systemctl status nginx, ss -tlnp, nginx -t, error.log, then files and permissions.
Part 2: Nginx in Docker
#	Symptom	Diagnosis	Root cause	Fix
6	pull access denied for web, repository does not exist	Read the command	--name was missing, so web was taken as the image name	docker run -d -p 8080:80 --name web nginx (options go before the image)
7	container name "/web" is already in use	docker ps -a	Container names must be unique, even for stopped containers	docker rm -f web, or use a different name
8	port is already allocated	docker ps, ss -tlnp	Host port already published by another container	Use a different host port (-p 8081:80)
9	curl: (52) Empty reply from server, no errors in docker logs	docker port, docker exec ... grep listen	Mapping -p 8081:81 pointed at a container port nothing listened on	Match the right side of -p to the listen port, or change listen to match
10	404, log shows "/var/www/mysite1/index.html" is not found	docker exec web grep root ..., error log	root pointed to a path that does not exist inside the container	Set root /usr/share/nginx/html; and reload
11	404, log shows "/linux-refresh/index.html" is not found	Error log path	root used a host (VM) path, but the container only sees mounted paths	Use the container-side path from the -v mount
12	add_header not visible with plain curl	curl -I	curl shows only the body by default, the header was already working	Use curl -I (headers only), -i (headers and body) or -v

Lessons

Edits made inside a container are lost when it is removed. Use volumes or a custom image for anything permanent.
Bind mounts are live links to the host. :ro stops the container from writing to them, and without it the container writes as root.
A path in -v left side is on the VM. A path on the right side or in root is inside the container.
"Empty reply" means the host port is published but nothing answers on the container port. "Connection refused" means the host port is not published.
The path in an Nginx "not found" error is exactly what it tried. Check that path inside the container with docker exec <name> ls <path>.
A valid config can still be wrong (wrong listen, wrong root), so Nginx logs no error for it.
Handy commands
bash
curl -I localhost:8080                 # headers only
curl -i localhost:8080                 # headers and body
docker logs web                        # container logs
docker exec web nginx -t               # test config inside the container
docker exec web nginx -s reload        # reload without restart
docker inspect web | grep -A 20 Mounts # check mounts
docker port web                        # check port mapping
