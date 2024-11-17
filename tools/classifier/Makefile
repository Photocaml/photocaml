.PHONY: default
default: all

.PHONY: venv
venv: .venv/touchfile

.venv/touchfile: requirements.txt
	python3.10 -m venv .venv
	. .venv/bin/activate; python -m pip install -r requirements.txt
	touch .venv/touchfile


.PHONY: all
all: venv
	. .venv/bin/activate; \
	python classify.py

