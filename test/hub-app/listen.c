/* What Windows' firewall does when a program takes calls from everywhere, for comparison (firewall.ps1):
 *   hub-listen.exe tcp|udp      on a port of the system's choice, three seconds */
#include <winsock2.h>
#include <windows.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char* argv[])
{
	WSADATA data;
	struct sockaddr_in at = { .sin_family = AF_INET };
	const int tcp = (argc > 1) && (strcmp(argv[1], "tcp") == 0);
	if (WSAStartup(MAKEWORD(2, 2), &data) != 0)
		return 1;
	const SOCKET s = socket(AF_INET, tcp ? SOCK_STREAM : SOCK_DGRAM, 0);
	if ((bind(s, (struct sockaddr*)&at, sizeof(at)) != 0) || (tcp && (listen(s, 1) != 0)))
		return 1;
	printf("%s: listening\n", argv[1]);
	Sleep(3000);
	return 0;
}
