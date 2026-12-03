#!/usr/bin/env python3
import json, sys
from pathlib import Path
root = Path(__file__).parent
cfg = json.loads((root / 'fixture.json').read_text())
args = sys.argv[1:]
with (root / 'invocations.jsonl').open('a') as log:
    log.write(json.dumps(args) + '\n')
if args == ['--version']:
    print('fake-acp 1.0'); sys.exit(0)
if args == ['models']:
    print('You are logged in with grok.com.\nDefault model: fallback-model\nAvailable models:\n  * fallback-model (default)')
    sys.exit(0)
if args not in (['acp'], ['agent', 'stdio']):
    sys.exit(2)
for raw in sys.stdin:
    frame = json.loads(raw)
    method = frame.get('method')
    with (root / 'methods.jsonl').open('a') as log:
        log.write(json.dumps(method) + '\n')
    error = None
    if method == 'initialize':
        result = {'agentCapabilities':{'promptCapabilities':{'image':True}},
                  'authMethods':cfg.get('auth_methods', [{'id':'cursor_login'}]),
                  '_meta':{'modelState':{'currentModelId':'fixture-model',
                       'availableModels':[{'modelId':'fixture-model','name':'Fixture model'}]}}}
        if 'version' in cfg: result['protocolVersion'] = cfg['version']
        if cfg.get('initialize_error'): error = 'fixture handshake failure'
    elif method == 'authenticate':
        (root / 'selected_auth.json').write_text(json.dumps(frame['params']['methodId']))
        result = {}
        if cfg.get('auth_error'): error = 'authentication required'
    elif method == 'session/new':
        result = {'sessionId':'fixture-session','models':{'currentModelId':'fixture-model',
                  'availableModels':[{'modelId':'fixture-model','name':'Fixture model'}]}}
        if cfg.get('session_error'): error = 'fixture session unavailable'
        if cfg.get('session_auth_required'): error = 'authentication required'
    else:
        result = {}
    reply = {'jsonrpc':'2.0','id':frame['id']}
    if error: reply['error'] = {'code':-1,'message':error}
    else: reply['result'] = result
    print(json.dumps(reply), flush=True)
