# Copyright (C) 2026 Qore Technologies, s.r.o.
#
# Child process of ListenerAddress.qtest: child.q <host key> <bind address> <sandbox: none|allow|denied address>
# starts a listener with the bind address and prints the loopback addresses that accept a connection on its port

%modern
%no-child-restrictions

%requires ssh

%exec-class Child

class Child {
    constructor() {
        (string host_key, string address, string sandbox) = (shift ARGV, shift ARGV, shift ARGV);
        Program p(PO_NEW_STYLE);
        p.loadModule("ssh");
        p.parse("Qore::Ssh::SshServer sub start(string host_key, string address) {
    Qore::Ssh::SshServer server(<Qore::Ssh::SshServerConfig>{
        'name': 'listener-address',
        'listeners': (<Qore::Ssh::SshListenerConfig>{
            'name': 'main',
            'bind_address': address,
            'port': 0,
            'host_keys': (host_key,),
            'enabled_auth_methods': ('none',),
        },),
    });
    server.start();
    return server;
}", "listener");
        if (sandbox != "none") {
            SandboxManager sm();
            sm.setFilesystemDefaultPolicy(True);
            sm.setNetworkDefaultPolicy(True);
            sm.setNetworkBindDefaultPolicy(True);
            if (sandbox != "allow") {
                sm.addNetworkDeniedIPRange(sandbox + "/32");
            }
            p.setSandboxManager(sm);
        }
        Qore::Ssh::SshServer server;
        try {
            server = p.callFunction("start", host_key, address);
        } catch (hash<ExceptionInfo> ex) {
            printf("RESULT %s\n", ex.err);
            return;
        }
        on_exit server.stop();
        int port = server.getStatus().listeners[0].bound_port;
        list<string> l();
        foreach string addr in (("127.0.0.1", "127.0.0.2", "127.0.0.3")) {
            try {
                Socket s();
                s.connect(sprintf("%s:%d", addr, port), 5s);
                push l, addr;
            } catch (hash<ExceptionInfo> ex) {
                if (ex.err != "SOCKET-CONNECT-ERROR") {
                    rethrow;
                }
            }
        }
        printf("RESULT %s\n", l.join(","));
    }
}
