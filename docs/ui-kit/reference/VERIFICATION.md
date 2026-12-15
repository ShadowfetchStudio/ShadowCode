# Reference verification
- ZIP entry integrity and required docs: checked.
- All JSON parses and all six avatar PNGs decode at 256×256: checked.
- Embedded JavaScript extracted and checked with Node --check: passed.
- Browser interaction/rendering: NOT RUN. A Playwright/Chromium attempt could not launch because the local Chromium wrapper pointed at an unavailable binary. Open index.html on the Mac and verify room create/rename/delete, demo message, navigation, agent profile inspector, light/dark and compact window before using the concept as a visual reference.
- The HTML is an original locally opening concept, not a production Mac app. All example data are synthetic; no real connection, file edit, inference, account, service or backend. Room changes are session-only.
- Native SwiftUI implementation, runtime integration, accessibility, real Mac UI screenshots and performance are unverified. See spec/12 for acceptance requirements.
