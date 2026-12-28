# Experiment D: do RDP apps accept Blood's TLS?

A small server in Blood that answers an RDP app's greeting, starts Blood's TLS 1.3, and says how far the app gets. There's no screen behind it. The results are in the [plan](../../PLAN.md), under milestone 5.

```bash
blood build d_rdp.main --release -o d_rdp
```

```bash
./d_rdp 127.0.0.1:3391 cert.pem key.pem
```

Then connect an RDP app to `localhost:3391`. The certificate can be self-made, with RSA or P-256. `COMPLETE` means that the app got as far as sending its login. Passwords are never shown, only their length.
