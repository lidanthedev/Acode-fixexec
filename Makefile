CC      ?= cc
CFLAGS  ?= -O2
SHARED   = -shared -fPIC

PREFIX  ?= /usr/local
LIBDIR   = $(PREFIX)/lib
SO       = fixexec.so

all: $(SO)

$(SO): src/fixexec.c
	$(CC) $(CFLAGS) $(SHARED) -o $@ src/fixexec.c -ldl

install: $(SO)
	install -Dm755 $(SO) $(DESTDIR)$(LIBDIR)/$(SO)

# Uninstall just removes the shared object (profile.d entry is removed by hand).
uninstall:
	rm -f $(DESTDIR)$(LIBDIR)/$(SO)

clean:
	rm -f $(SO)

.PHONY: all install uninstall clean