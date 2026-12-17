FASM = fasm

all: server client

server: server.asm
	$(FASM) server.asm server
	chmod +x server

client: client.asm
	$(FASM) client.asm client
	chmod +x client

clean:
	rm -f server client
