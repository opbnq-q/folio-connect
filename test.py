import os, json, subprocess, tempfile
from pathlib import Path
with tempfile.TemporaryDirectory() as folder:
    exe = Path(__file__).parent / "plugins/folio-connect/bin/folio-mcp"
    server = subprocess.Popen([exe], text=True, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              env={"CFFIXED_USER_HOME":folder,"HOME":folder})
    def request(method, params=None):
        print(json.dumps(dict(jsonrpc="2.0", method=method, id=1, params=params or {})), file=server.stdin, flush=True)
        return json.loads(server.stdout.readline())["result"]
    def call(tool, **args):
        return request("tools/call",dict(name=tool, arguments=args))
    assert request("initialize",dict(protocolVersion="2025-06-18"))["protocolVersion"]=="2025-06-18"
    assert len(request("tools/list")["tools"])==4
    assert call("folio_search",query="")["isError"]
    root=Path(folder)/"Library/Application Support/Folio/Connect"
    root.mkdir(parents=True)
    exchange=root/"Shared.json"
    exchange.write_text(json.dumps(dict(updated="test",pages=[dict(id="a",title="sample",text="test")],drafts=True)))
    assert "sample" in call("folio_search",query="test")["content"][0]["text"]
    assert "test" in call("folio_read",id="a")["content"][0]["text"]
    assert call("folio_read",id="../")["isError"]
    assert call("folio_agenda")["isError"]
    assert "Awaiting" in call("folio_propose_note",title="test",body="test draft")["content"][0]["text"]
    assert len(list((root/"Inbox").glob("*.json")))==1
    exchange.unlink()
    assert call("folio_read",id="a")["isError"]
    server.stdin.close()
    assert server.wait(timeout=2)==0
    print("PASS Folio Connect · MCP, search, read, consent, draft inbox, revocation")
