# Simple Makefile for Plant Care DB C++ Client
# 
# Usage:
#   make          - Build everything
#   make run      - Build and run example
#   make clean    - Clean build files

CXX = g++
CXXFLAGS = -std=c++17 -Wall -Wextra -O2
LDFLAGS = -lpqxx -lpq

# Source files
SRCS = plantcare_db.cpp
HEADERS = plantcare_db.hpp
MAIN = main.cpp

# Output
LIB = libplantcare_db.a
EXAMPLE = plantcare_example

# Detect OS for include paths
UNAME := $(shell uname)
ifeq ($(UNAME), Darwin)
    # macOS with Homebrew
    CXXFLAGS += -I/opt/homebrew/include -I/usr/local/include
    LDFLAGS += -L/opt/homebrew/lib -L/usr/local/lib
else
    # Linux (Arch, Ubuntu, etc.)
    CXXFLAGS += $(shell pkg-config --cflags libpqxx 2>/dev/null)
    LDFLAGS += $(shell pkg-config --libs libpqxx 2>/dev/null)
endif

.PHONY: all clean run

all: $(EXAMPLE)

# Build static library
$(LIB): plantcare_db.o
	ar rcs $@ $^

plantcare_db.o: plantcare_db.cpp $(HEADERS)
	$(CXX) $(CXXFLAGS) -c $< -o $@

# Build example
$(EXAMPLE): $(MAIN) $(LIB)
	$(CXX) $(CXXFLAGS) $< -L. -lplantcare_db $(LDFLAGS) -o $@

# Build and run
run: $(EXAMPLE)
	@echo ""
	@echo "Running example..."
	@echo ""
	./$(EXAMPLE)

# Clean
clean:
	rm -f *.o $(LIB) $(EXAMPLE)

# Install (optional)
install: $(LIB)
	install -d $(DESTDIR)/usr/local/lib
	install -d $(DESTDIR)/usr/local/include/plantcare
	install -m 644 $(LIB) $(DESTDIR)/usr/local/lib/
	install -m 644 $(HEADERS) $(DESTDIR)/usr/local/include/plantcare/