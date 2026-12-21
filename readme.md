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

