/* Copyright (C) 2026 Qore Technologies, s.r.o.
   SPDX-License-Identifier: MIT

   A stand-in for the host name lookup, preloaded by ListenerAddress.qtest.
   The name "listener.test" has the addresses 127.0.0.1 and 127.0.0.2 in the first lookup of the process and the
   address 127.0.0.3 in each later one; "same.test" always has 127.0.0.1, and "mixed.test" 127.0.0.1 and 192.0.2.1.
   Each lookup of these names writes a line to the standard error output.  */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <netdb.h>
#include <pthread.h>
#include <stdio.h>
#include <string.h>

typedef int (*lookup_t)(const char*, const char*, const struct addrinfo*, struct addrinfo**);

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static int count = 0;

int getaddrinfo(const char* host, const char* service, const struct addrinfo* hints, struct addrinfo** result) {
    lookup_t next = (lookup_t)dlsym(RTLD_NEXT, "getaddrinfo");
    if (host && !strcmp(host, "same.test")) {
        fprintf(stderr, "LOOKUP %s\n", host);
        return next("127.0.0.1", service, hints, result);
    }
    int mixed = host && !strcmp(host, "mixed.test");
    if (!host || (!mixed && strcmp(host, "listener.test"))) {
        return next(host, service, hints, result);
    }
    fprintf(stderr, "LOOKUP %s\n", host);
    pthread_mutex_lock(&lock);
    int n = mixed ? 0 : count++;
    pthread_mutex_unlock(&lock);
    if (n) {
        return next("127.0.0.3", service, hints, result);
    }
    int rc = next("127.0.0.1", service, hints, result);
    if (!rc) {
        struct addrinfo* last = *result;
        while (last->ai_next) {
            last = last->ai_next;
        }
        rc = next(mixed ? "192.0.2.1" : "127.0.0.2", service, hints, &last->ai_next);
    }
    return rc;
}
