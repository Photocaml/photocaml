build-watch:
	dune build @all --watch

watch:
	fswatch -o src/server/main.exe -l 2 | xargs -L1 bash -c \
	"killall main.exe || true; (src/server/main.exe || true) &"

serve:
	dune build @photocaml && dune exec src/bin/photocaml.exe --\
		--log-level=debug


clean-test-caches:
	rm -rf db.sqlite cache

run-full-scan-test: clean-test-caches
	dune exec src/bin/photocaml.exe -- scan
