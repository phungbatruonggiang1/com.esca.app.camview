# ESCA AI Perception

General machine vision on the DX-U2100's cameras (design board 4):
detection, counting, tracking and zones, from the general pipeline of
esca-visiond. Replaces the Raspberry Pi camera viewer, which stays on the
`flutter` branch.

| Tab | Shows |
|---|---|
| Live | The picture with boxes (track and score), zones and count lines; today's crossings, what is in frame, the last event, the pipeline's rate |
| Cameras | Every source of esca-camerad, live; adding one (RTSP, USB) |
| Tasks | Detect, count, track; OCR, classify and safety gear when a model for them is installed; the GPU budget |
| Zones | Drawing zones and lines on the picture; each zone's rule: class, time inside, notify Home, send to the cloud, switch a device |
| Events | Zone events with the box, marking a false alarm |
| Statistics | Crossings in and out, peak occupancy, zone events today, 7 or 30 days; per hour; CSV export |
| Text | What an OCR model read, searchable |

## How it works

The pipeline (Vision1 `CreatePipeline` kind `general`) reports `Results`
and `Event` (enter, leave, cross). Zones and lines go to it with `SetZones`
and `SetLines`. Rules run in this application while it is open: something
of the rule's class inside a zone longer than its time is shown on Home
(Notification1 `Notify`), sent to the cloud (Cloud1 `ReportEvent`) and, if
the rule names a device, switches it (Iot1 `Command`, which esca-guardd
checks).

Pictures come from esca-camerad's shared-memory ring (`lib/camera_feed.dart`,
the same code as ADAS Perception). Zones and events are kept in
`$XDG_DATA_HOME/esca/perception/` (events for 30 days).

## Building and testing on the development host

    flutter pub get
    flutter analyze
    flutter test

`test_screenshots/` renders every tab in both themes.
