Maintenance release for FAV.

- Strengthened SSH host key verification by updating dartssh2 to 4.4.0.
- Migrated the interface to the standalone Material UI package.
- Updated Flutter, Android build tools, file selection and local storage dependencies.

This release provides signed Android APKs, an Android App Bundle, Linux x64 AppImage and DEB packages, and SHA-256 checksums.

Google Play and GitHub APKs use different signing keys. To switch channels, export a FAV backup, uninstall the current app, install the app from the new channel, and restore the backup.
