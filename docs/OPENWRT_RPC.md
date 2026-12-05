# OpenWrt RPC integration

## Endpoint configuration

The default LuCI ubus path is defined exactly once in `UbusEndpointConfig.defaultRpcPath`. Feature code must not contain endpoint strings, concatenate URL paths, or instantiate Dio. A router profile may override the configured RPC path through `UbusEndpointConfig(rpcPath: ...)`.

If a future firmware exposes a different RPC transport or protocol, add a new adapter/profile behind the app's RPC client contract. Keep feature repositories and UI independent of endpoint location.

## Initial JSON-RPC contract

The current adapter sends JSON-RPC 2.0 calls using this envelope:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "call",
  "params": ["<session-id>", "<object>", "<method>", {}]
}
```

The ubus response commonly contains a `result` array whose first item is the ubus status code and whose second item is returned object data.

## Authentication

The login call uses object `session`, method `login`, and username/password arguments. A successful response should contain `ubus_rpc_session`. The session identifier is then passed as the first parameter for subsequent calls.

## Compatibility

- Endpoint path, RPC methods, ACLs, and response fields depend on LuCI/rpcd packages and firmware configuration.
- A successful login does not imply permission to call every system, network, wireless, firewall, or service method.
- Session expiry and re-authentication belong in the session manager, not individual feature screens.
- Prefer HTTPS. Never silently disable certificate validation.
- Optional modules must be discovered at runtime; absence is a supported state.
