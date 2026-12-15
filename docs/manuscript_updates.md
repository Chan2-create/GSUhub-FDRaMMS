# Manuscript updates: Chapter 3

Paragraphs ready to paste into Chapter 3 (Methodology / System Design). They describe what GSUhub does as of 5 December 2026. Section names are suggestions; move each paragraph to wherever it fits our outline.

> **Before pasting: check this note.** The six features were checked field by field against GSU's Work Order Form (FM-DOrSU-GENSRVC-04, Issue 01 Rev 00, effective 07.22.2022). The validation paragraph at the end also names the Preventive Maintenance card and the Observation Report (FM-DOrSU-SSU-02), as the brief asked. Confirm those two comparisons against the paper forms before it goes in. Delete this note afterwards.

---

## 3.x New workflow features drawn from GSU's paper forms

### Diagnosis

Once the work has started, the assigned Utility personnel record a diagnosis: what they found to be the cause of the damage. The system requires a diagnosis before the work can be put on hold or the accomplishment report can be submitted, and the database refuses either step without it. The diagnosis is shown to the Administrator on the work order page and the damage report page. It is also added to the report's timeline and kept in the maintenance history of the room, building or equipment, so the cause found the last time is on hand when the same item fails again. Personnel can correct the diagnosis while the work is open. Each change is recorded in the audit log with the old and new text.

### Putting work on hold

Work cannot always continue once it has started. On a work order that is In Progress, the Utility personnel can choose "Put on hold" and pick a reason: parts not available, equipment not available, waiting for access, or another reason in their own words. The work order and its damage report move to On Hold. The Administrator is notified with the reason, and can reschedule or reassign the work from the work order page. The requestor sees "On Hold" on the report, together with the reason. While work is on hold, its tasks cannot be changed. The personnel resume the work when what it was waiting for is available, which returns it to In Progress. The Administrator can also resume it. Only In Progress ↔ On Hold moves are allowed, and the database enforces this together with the existing status rules.

### Issuing and returning materials (Qty IN / Used / Qty OUT)

Materials the Administrator has pre-assigned to a work order are issued when they are handed to the personnel. Issuing deducts them from stock at that moment and records an issuance transaction. Material that is issued but not used can be returned from the work order on the personnel's phone. It goes back into stock as a "returned" transaction, and the Administrator is notified. For each material, the work order shows a reconciliation of the amount issued (Qty IN), used, and returned (Qty OUT). The amount used plus the amount returned can never exceed the amount issued. This is checked on the server, so neither app can record more than was handed over. Materials that were pre-assigned but never issued are deducted from stock when the accomplishment report records them as used, as before.

### Requestor confirmation ("Conformed by")

When the Administrator approves and signs off the work, the requestor is notified and asked whether the damage is fixed. The requestor answers "It's fixed" or "Not fixed". A "Not fixed" answer needs a short reason and may include a photo. That answer notifies the Administrator, who can reopen the work for rework: the work order returns to In Progress with the same personnel, who are notified along with the requestor. The requestor is asked again after the next sign-off. If the requestor does not answer within a set number of working days (three by default, changed under Settings → Repair confirmation), the system confirms the repair automatically, and the timeline says it was confirmed automatically. The service can be rated only after the repair is confirmed fixed.

### Workmanship rating labels

The requestor still rates the service on three five-star scales: response time, service quality and overall satisfaction. Each star level now carries the wording of the Workmanship Rating on GSU's Work Order Form: 5 Outstanding, 4 Very Satisfactory, 3 Satisfactory, 2 Unsatisfactory, and 1 Poor. The label appears next to the stars when rating and when viewing a rating. The same labels are used for the average ratings in Analytics and in the exported reports.

### Date needed

When submitting a damage report, the requestor may give an optional date by which the repair is needed. The date is chosen from working days only; weekends and the holidays set by the Administrator cannot be picked. The Administrator sees the date needed on the report page. When scheduling, assigning or rescheduling the work, the Administrator is warned if the chosen date is later than the date needed. The warning does not block the choice; the Administrator decides.

### The full flow on the timeline

The work order and report timelines show each step in order: Diagnosis recorded → (On hold → Resumed) → Work submitted for review → Approved and signed off → Confirmed by requestor → Rated. When the requestor says the repair is not fixed and the work is reopened, the timeline shows that too, followed by the repeated steps.

---

## 3.x Steps the system already has that the manuscript does not yet describe

### Review and sign-off ("Inspected by")

When the Utility personnel finish the work, they submit an accomplishment report with completion notes, photos of the finished work and the materials used. The work order then moves to For Review. The Administrator reviews the report and either approves and signs off the work, which completes the work order and its damage report, or sends it back for rework with a note, which returns it to In Progress. The note is shown to the personnel. The account of the Administrator who reviewed the report and the time of the review are stored with the report. This replaces the "Inspected by" signature on the paper form.

### Start and finish times recorded automatically

The system records the work's times as they happen instead of having them written in. The start time is set when the personnel start the work, or when they first act on one of its tasks. The finish time is set when the accomplishment report is submitted, and the completion date when the Administrator signs off the work. These correspond to the "Date/Time Started", "Time Finished" and "Date Completed" fields of the Work Order Form.

### Tool conditions

Figure 15 records a tool's condition as Excellent, Good, Fair or Poor. Broken was added at the request of the GSU Administrator, and Poor was then removed because Broken covers it. The conditions are now Excellent, Good, Fair and Broken. Fair means the tool is worn but can still be used, so it stays available. Broken means it cannot be used, so the system sends it to repair when it is returned. When a technician borrows a tool, or the Administrator checks one out, the work order it is for is chosen, or "Not for a work order" is.

### Confirming or declining a tool request

A technician who needs a tool scans its QR code, which sends the request to the General Services Unit. The request appears on the first line of the Administrator's tools list with who is asking, when, and for which work order. The Administrator confirms the checkout, and the technician may then take the tool, or declines it and picks a reason: needed for another job, tool is not available, tool has a problem, asked by mistake, or another reason in their own words. The technician is notified with the reason. When a tool is returned, the Administrator confirms the return, or marks it as not received yet, and the tool stays recorded under the technician until it is.

### The Work Order Reports page

The page of the Administrator's console that lists the submitted reports, which the manuscript's text and figures call Damage Reports, is now named Work Order Reports, at the request of the GSU Administrator. The records on it are still called damage reports. Figures that show the sidebar should be captured again.

### Work order reports by service

The Administrator can read and print the work order report for a day, week, month, quarter, year or chosen dates, for all work or for one service: Electrical, Aircon Maintenance, Plumbing, or General Services (Structural, Carpentry, Cleaning and Sanitation, and General Maintenance). The seven damage categories are unchanged. The report counts the work orders raised in the period, those carried over from earlier and still unfinished, those completed and those not yet completed, and lists each with the person who requested it.

### Per-user login and audit log in place of signatures

Every user signs in with their own account, and every action is carried out under that account. The system records who did what and when in an audit log: submitting, reviewing, assigning, starting, holding, resuming, completing, signing off, confirming and rating. Each damage report also keeps a status history. Because each step is tied to a signed-in person and a time, these records replace the handwritten signatures of the "Requested by", "Assigned to", "Inspected by" and "Conformed by" fields.

### Acknowledgment notification in place of the "Received" stamp

As soon as a damage report is submitted, the requestor receives an acknowledgment notification ("Report received") saying that the General Services Unit has received it, with the report's reference number. This replaces the "Received" stamp on the paper form. The requestor is then notified as the report moves through each stage.

---

## 3.x Validation against GSU's forms

The six features above were validated against the three paper forms the General Services Unit uses: the Work Order Form (FM-DOrSU-GENSRVC-04), the Preventive Maintenance card, and the Observation Report (FM-DOrSU-SSU-02). Each field on these forms was matched to where the system records it. The Work Order Form's Date Needed, Materials & Tools Reconciliation (Qty IN / Used / Qty OUT), Conformed by and Workmanship Rating fields led to the Date Needed, issuing and returning of materials, requestor confirmation and rating label features. Its work details and time fields are covered by the diagnosis and the automatically recorded start and finish times. Preventive maintenance scheduling is outside the scope of this version.
