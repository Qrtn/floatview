PREFIX ?= /opt/homebrew

build: floatview

floatview: main.swift
	swiftc -O main.swift -o floatview

install: build
	install -d "$(PREFIX)/bin"
	install -m 0755 floatview "$(PREFIX)/bin/floatview"
	@echo "installed to $(PREFIX)/bin/floatview"

uninstall:
	rm -f "$(PREFIX)/bin/floatview"

clean:
	rm -f floatview

.PHONY: build install uninstall clean
