all: build-watch

node-deps:
	yarn

opam-deps:
	opam install . --deps-only --yes

release-build:
	dune build @photocaml --profile=release

build-watch:
	dune build @photocaml @ocaml-index --watch

killall:
	killall -SIGKILL photocaml.exe || true

start: killall
	./photocaml.exe --interface=0.0.0.0 --no-tls --log-level=debug  &

serve: start
	fswatch -o ./photocaml.exe www/static/** www -l 1 | xargs -L1 bash -c \
	"killall -SIGKILL photocaml.exe || true; \
	(CAQTI_DEBUG_PARAM=true ./photocaml.exe --interface=0.0.0.0 --no-tls --log-level=debug || true) &"

clean-test-caches:
	rm -rf data/db.sqlite cache

run-full-scan-test: clean-test-caches
	dune exec src/bin/photocaml.exe -- scan

docker-build:
	docker build .

docker-up:
	docker-compose pull
	docker-compose up --force-recreate --build -d
	docker image prune -f

docker-tests:
	docker build . --target tests
