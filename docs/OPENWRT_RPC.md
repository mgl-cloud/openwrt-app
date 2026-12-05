# OpenWrt RPC integration

## Initial transport contract

The app targets the LuCI ubus JSON-RPC endpoint, commonly exposed at `/ubus`. The request envelope used by the initial client is:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "call",
  "params": ["<session-id>", "<object>", "<method>", {}]
}
```

The ubus response commonly contains a `result` array whose first item is the ubus status code and whose second item is the returned object.

## Authentication

The login call uses object `session`, method `login`, and username/password arguments. A successful response should contain `ubus_rpc_session`. The session identifier is then passed as the first parameter for subsequent calls.

## Compatibility caveats

- `/ubus`, RPC method availability, ACLs, and response fields depend on the installed LuCI/rpcd packages and firmware configuration.
- The transport does not assume every OpenWrt installation exposes every feature.
- A successful login does not imply permission to call system, network, wireless, firewall, or service methods.
- Session expiry and re-authentication will be managed above the transport layer.
- HTTPS should be preferred. The app must not silently disable certificate validation.
