REMOTE_USER = subhams
REMOTE_HOST = athena.dialup.mit.edu
REMOTE_DIR = ~/www

.PHONY: all build check clean preview serve

all: build

build:
	./build.sh

check: build
	python3 check.py

preview:
	hugo server --buildDrafts --renderToMemory

serve: check
	rsync -avz --delete site/ $(REMOTE_USER)@$(REMOTE_HOST):$(REMOTE_DIR)/

clean:
	rm -rf site
