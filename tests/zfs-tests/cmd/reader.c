// A reader for testing that upgrading a read-only fs to a read/write fs does
// not close the file or otherwise cause subsequent reads to error out.
//
// This program expects one argument; a file (of nonzero length) it can open
// for repeated reads.  It opens the file and re-reads the first byte over
// and over until it receives (any) input on STDIN, at which point it exits
// and returns 0.
//
// If at any point a read fails, it immediately exits and returns 2.
//
// A return of 1 indicates an unrelated error; something wrong in poll()
// (which is used to monitor STDIN) or the designated read file being
// unavailable.

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int
main(int argc, char **argv)
{
	struct pollfd pfd;
	unsigned char scratch;
	const char *path;
	ssize_t n;
	int fd;
	int done = 0;

	if (argc != 2) {
		(void) fprintf(stderr, "usage: %s <file>\n", argv[0]);
		return (1);
	}

	path = argv[1];
	fd = open(path, O_RDONLY);
	if (fd < 0) {
		(void) fprintf(stderr, "open(\"%s\"): %s\n", path,
		    strerror(errno));
		return (1);
	}

	(void) printf("PID:  %ld\n", (long)getpid());
	(void) printf("Path: %s\n", path);
	(void) fflush(stdout);

	pfd.fd = STDIN_FILENO;
	pfd.events = POLLIN;

	while (!done) {
		int pr;

		pr = poll(&pfd, 1, 0);
		if (pr < 0) {
			if (errno == EINTR)
				continue;
			(void) fprintf(stderr, "poll: %s\n", strerror(errno));
			(void) close(fd);
			return (1);
		}
		if (pr > 0 && (pfd.revents & (POLLIN | POLLHUP | POLLERR)))
			done = 1;

		n = pread(fd, &scratch, 1, 0);
		if (n != 1) {
			(void) fprintf(stderr, "pread: n=%zd errno=%s\n", n,
			    strerror(errno));
			(void) close(fd);
			return (2);
		}

		(void) usleep(250);
	}

	(void) close(fd);
	return (0);
}
