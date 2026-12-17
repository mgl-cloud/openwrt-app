# Runtime screenshots

Place genuine screenshots captured from the running application in this directory. Do not use design mockups, browser-only mockups, or operating-system error dialogs as product screenshots.

Recommended layout and filenames:

```text
docs/screenshots/
├── mobile/
│   ├── dashboard.png
│   ├── devices.png
│   ├── wifi.png
│   ├── network-firewall.png
│   └── system-maintenance.png
├── desktop/
│   ├── dashboard.png
│   └── router-management.png
└── luci/
    ├── overview-desktop.png
    ├── overview-mobile.png
    └── settings-form.png
```

Use PNG or WebP. Keep the original resolution; avoid adding decorative frames or captions over the UI. Before committing, redact public IP addresses, serial numbers, MAC addresses, SSID credentials, passwords, session identifiers and any other private router details.

When screenshots are added, link them from the root README and the Chinese README. Capture the Flutter clients and LuCI theme from real running instances so that each image represents the actual build being documented.
