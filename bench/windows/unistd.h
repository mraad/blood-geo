// What the C code of the Zen C benchmark programs needs from POSIX, for Windows. unistd.h and sys/mman.h both lead here.
#pragma once
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#define NOGDI  // it has a function Polygon
#include <windows.h>
#undef far
#undef near
#include <io.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <time.h>

#define STDOUT_FILENO 1
#define CLOCK_MONOTONIC 1
static inline int clock_gettime(int id, struct timespec* ts) {
	LARGE_INTEGER t, f;
	(void)id;
	QueryPerformanceCounter(&t);
	QueryPerformanceFrequency(&f);
	ts->tv_sec = t.QuadPart / f.QuadPart;
	ts->tv_nsec = (long)(t.QuadPart % f.QuadPart * 1000000000 / f.QuadPart);
	return 0;
}

#define PROT_READ 1
#define MAP_PRIVATE 2
#define MAP_FAILED ((void*)-1)
static inline void* mmap(void* at, size_t size, int prot, int flags, int fd, long off) {
	(void)at; (void)size; (void)prot; (void)flags; (void)off;
	HANDLE m = CreateFileMappingA((HANDLE)_get_osfhandle(fd), NULL, PAGE_READONLY, 0, 0, NULL);
	void* p = m ? MapViewOfFile(m, FILE_MAP_READ, 0, 0, 0) : NULL;
	if (m) CloseHandle(m);
	return p ? p : MAP_FAILED;
}
static inline int munmap(void* p, size_t size) { (void)size; return UnmapViewOfFile(p) ? 0 : -1; }

typedef HANDLE pthread_t;
struct pthread_start { void* (*run)(void*); void* arg; };
static inline DWORD WINAPI pthread_entry(void* p) {
	struct pthread_start s = *(struct pthread_start*)p;
	free(p);
	s.run(s.arg);
	return 0;
}
static inline int pthread_create(pthread_t* t, void* attr, void* (*run)(void*), void* arg) {
	struct pthread_start* s = (struct pthread_start*)malloc(sizeof *s);
	(void)attr;
	if (!s) return 1;
	s->run = run;
	s->arg = arg;
	*t = CreateThread(NULL, 0, pthread_entry, s, 0, NULL);
	if (!*t) free(s);
	return *t ? 0 : 1;
}
static inline int pthread_join(pthread_t t, void** out) {
	(void)out;
	WaitForSingleObject(t, INFINITE);
	return CloseHandle(t) ? 0 : 1;
}
