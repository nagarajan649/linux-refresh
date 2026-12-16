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

