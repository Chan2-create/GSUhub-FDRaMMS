# Mobile Actions After Redesign (Phase 5)

This document compares the available user actions in the Faculty and Utility mobile apps after the Phase 1-4 redesign.

## Faculty App (Requestor)

### Home Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Go to Reports | Bottom nav | Tab | Home tab | "Reports" tab |
| Submit damage report | Bottom nav | Button | Gold + button in bar | Gold + button in bar (center) |
| View notifications | Bottom nav | Tab | Notifications tab | "Notifications" tab |
| Go to profile | Bottom nav | Tab | Profile tab | "Profile" tab |
| View greeting/stats | Home | Card | Hero card | Greeting card + 2×2 grid |
| Filter reports by status | Stats grid | Tap tile | N/A | Tap tile → My Reports filtered |
| View recent reports | Home | Card list | Report rows | Recent reports cards |
| See all reports | Home | Link | N/A | "See all" link → My Reports |

### My Reports Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Filter by status | Chips | Tap | Pending / In Progress / Completed | Same |
| Search reports | Search field | Type | Search box | Same |
| Open report detail | Report row | Tap | Card → Detail | Card → Detail |
| Go back to home | Nav tab | Tap | Home tab | Home tab |

### Submit Report Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Fill in form fields | Form | Enter | Text fields | Same |
| Take/upload photo | Photo | Tap | Camera/gallery | Same |
| Submit report | Form | Button | Submit button | Submit button |
| Go back | Header | Tap | Back arrow | Back arrow (compact header) |

### Report Detail Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View timeline | Detail | Scroll | Timeline view | Same |
| Confirm completion | Detail | Button | Confirm button | Same |
| Rate work | Detail | Button | Rate button | Same |
| View map | Detail | Tap | Map link | Same |
| Go back | Header | Tap | Back arrow | Back arrow (compact header) |

### Notifications Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Mark as read | Notification | Tap | Individual | Same |
| Mark all as read | Header | Button | Mark all | Same |
| Tap notification | List | Tap | Opens report | Same |

### Profile Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View profile info | Card | Display | Indigo card | White card |
| Change theme | Settings | Segmented button | N/A | Light/Dark/System |
| Logout | Button | Tap | Logout button | Logout button |
| View account info | Sections | Display | Same | Same |

---

## Utility App (Personnel)

### Home Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Go to Tasks | Bottom nav | Tab | Tasks tab | Tasks tab |
| Scan code | Bottom nav | Button | Gold + button in bar | Gold + button in bar (center) |
| View Materials | Bottom nav | Tab | Materials tab | Materials tab |
| Go to profile | Bottom nav | Tab | Profile tab | Profile tab |
| View greeting/stats | Home | Card | Hero card | Greeting card + 2×2 grid |
| Filter work by status | Stats grid | Tap tile | N/A | Tap tile → Tasks filtered |
| View today's jobs | Home | Card list | Work order rows | Work order cards |

### Tasks Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View task list | Screen | Display | List view | Same |
| Filter by status | Tabs/Chips | Tap | Various | Same |
| Open work order | Row | Tap | Card → Detail | Card → Detail |
| Switch view | Header | Toggle | List/Board | Same |

### Work Order Detail Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View diagnosis | Detail | Scroll | Diagnosis section | Same |
| Mark on hold/resume | Detail | Button | On hold button | Same |
| Issue materials | Detail | Button | Issue button | Same |
| View materials issued/used | Detail | List | Materials list | Same |
| Submit accomplishment | Detail | Form | Accomplishment report | Same |
| Go back | Header | Tap | Back arrow | Back arrow (compact header) |

### Materials & Tools Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View waiting materials | Section | Display | "Waiting for you" | Same |
| View checked out tools | Section | Display | "Tools with you" | Same |
| View materials on jobs | Section | Display | "Materials on open jobs" | Same |
| Scan to check out | Row menu | Tap | Scan button (⋮ menu) | Unified scan action |
| Scan to check in | Row | Tap | Scan button (repeated) | Unified scan action with ⋮ menu |
| Return material | Row | Tap | Return action | Return action in menu |

### Scanner Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Scan QR/barcode | Camera | Scan | Camera view | Same |
| Enter code manually | Input | Type | Manual entry | Same |

### Scan Result Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Confirm action | Dialog | Tap | Confirm button | Same |
| Cancel | Dialog | Tap | Cancel button | Same |
| Retry scan | Dialog | Tap | Retry button | Same |

### Notifications Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| Mark as read | Notification | Tap | Individual | Same |
| Mark all as read | Header | Button | Mark all | Same |
| Tap notification | List | Tap | Opens work order | Same |

### Profile Screen
| Action | Location | Type | Before | After |
|--------|----------|------|--------|-------|
| View profile info | Card | Display | Indigo card | White card |
| Change theme | Settings | Segmented button | N/A | Light/Dark/System |
| Logout | Button | Tap | Logout button | Logout button |
| View work info | Sections | Display | Same | Same |

---

## Summary of Changes

**New Actions Added:**
- Theme selection (Light/Dark/System) in Profile Settings
- Filter reports/work by tapping stats grid tiles
- "See all" link on home screens

**Relocated Actions:**
- Home: Greeting/stats moved from single hero card to greeting card + 2×2 grid
- Navigation: Bottom bar redesigned with floating pill design and center action button
- Headers: Inner pages now use compact header with back arrow (instead of full header)

**Preserved Actions:**
- All core functionality (submit, view, filter, rate, confirm) remains in same workflow
- All scanning and material management actions intact
- All notification management preserved
- All profile information and logout preserved

**Styling Changes Only (no functional changes):**
- Cards now use white/surface colors instead of indigo
- Text styling updated to match design system
- Spacing and layout refined for mobile
- Dark mode support added for all screens
