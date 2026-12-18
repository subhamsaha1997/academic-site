REMOTE_USER = subhams
REMOTE_HOST = athena.dialup.mit.edu
REMOTE_DIR = ~/www

.PHONY: all build check clean serve

all: build

build:
	./build.sh

check: build
	python3 check.py

serve:
	rsync -avz --delete site/ $(REMOTE_USER)@$(REMOTE_HOST):$(REMOTE_DIR)/

clean:
	rm -rf site
