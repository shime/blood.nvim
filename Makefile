NVIM ?= nvim

.PHONY: lint test build

lint:
	mise exec -- selene .

test: parser/blood.so
	$(NVIM) --clean --headless -n --cmd "set runtimepath^=." -c "luafile tests/run.lua"

build:
	$(NVIM) --clean --headless -l build.lua

# The revision lives in lua/blood/parser.lua, so a new pin rebuilds the parser.
parser/blood.so: lua/blood/parser.lua
	$(NVIM) --clean --headless -l build.lua
