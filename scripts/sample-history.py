# Writes sample transcripts for README screenshots. Usage: python3 sample-history.py <history.json>
# About 140 words per minute of speech, spread over the last 7 days with a realistic weekly shape.
import json, sys, uuid, datetime as dt
now = dt.datetime.now(dt.timezone.utc)
apps = {
    "Slack": "com.tinyspeck.slackmacgap", "Notes": "com.apple.Notes", "Mail": "com.apple.mail",
    "Google Chrome": "com.google.Chrome", "Messages": "com.apple.MobileSMS", "Claude": "com.anthropic.claudefordesktop",
    "Cursor": "com.todesktop.230313mzl4w4u92", "Xcode": "com.apple.dt.Xcode", "WhatsApp": "net.whatsapp.WhatsApp",
    "Microsoft Outlook": "com.microsoft.Outlook", "Calendar": "com.apple.iCal",
}
texts = [
 ("Slack", "Pushed the fix for the login redirect. Can someone review the PR before standup? It only touches the auth middleware, and the tests cover both the expired token and the missing cookie cases."),
 ("Cursor", "Refactor the sync engine so retries use exponential backoff with jitter, cap it at thirty seconds, and log every failed attempt with the request id so we can trace it later."),
 ("Mail", "Hi Sarah, thanks for the quick turnaround on the proposal. I reviewed the timeline and it works for us. Let's lock in the kickoff for Monday at ten, and I'll send the calendar invite with the agenda this afternoon."),
 ("Notes", "Launch checklist: finalize the pricing page, record the demo video, write the announcement post, schedule the newsletter for Tuesday morning, and line up three customers for quotes."),
 ("Claude", "The export button fails silently when the report has more than ten thousand rows. Expected a CSV download. Instead nothing happens and the console shows a timeout after sixty seconds."),
 ("Google Chrome", "How do I configure a Swift package to build a universal binary for both Apple Silicon and Intel Macs?"),
 ("Messages", "Running ten minutes late, grab us a table by the window if you get there first."),
 ("Slack", "Quick update on the release: all tests pass, the changelog is ready, and I will tag the build right after lunch. Ping me if anything else needs to make it in."),
 ("Notes", "Ideas for the weekend: finish the onboarding flow, write tests for the sync engine, and clean up the settings screen so the toggles line up."),
 ("Mail", "Following up on last week's call. Attached are the revised numbers for the third quarter. Let me know if anything looks off before Friday so we can update the board deck."),
 ("Slack", "Deploy finished. Monitoring looks clean, the error rate is flat, and median latency dropped by about twenty percent after the cache change."),
 ("Cursor", "Write a unit test for the date parser that covers leap years, daylight saving transitions, and timestamps without a timezone suffix."),
 ("Notes", "Meeting notes with Emily and Jake: we agreed to ship the mobile beta in two weeks, keep the free tier, and revisit team pricing after we hear from the first fifty accounts."),
 ("Notes", "Grocery list: oat milk, coffee beans, spinach, eggs, lemons, and something for dinner on Thursday."),
 ("Google Chrome", "Best practices for storing app preferences in SwiftUI with AppStorage and UserDefaults, and when to move to a file instead."),
 ("Slack", "Can we move the design review to three? The prototype needs one more pass on the empty states and the dark mode colors."),
 ("Claude", "Add keyboard shortcuts to the command palette: command K opens it, arrow keys move the selection, and escape closes it without losing the typed query."),
 ("Mail", "Hi Michael, great meeting you at the conference yesterday. I'd love to continue our conversation about the integration. Are you free for a call next Wednesday or Thursday afternoon?"),
 ("Notes", "Talk outline: why dictation beats typing for long thoughts, how the bridge between the app and the browser works, and a live demo with three different apps."),
 ("Cursor", "Explain what this regular expression does and rewrite it so it also accepts plus signs in the local part of an email address."),
 ("Slack", "Heads up, I'm out tomorrow afternoon for a dentist appointment. Jessica has the on-call pager until I'm back."),
 ("Messages", "Happy birthday! Hope the day is great. Dinner is on me next week, you pick the place."),
 ("Notes", "Weekly review: shipped the new onboarding, closed eleven bugs, and cut the cold start time in half. Next week we focus on search and the import flow."),
 ("Mail", "Hi team, a reminder that the office is closed on Friday for the holiday. Enjoy the long weekend and we'll regroup on Monday."),
 ("Slack", "Merged. Thanks for catching the race condition in the cancel path, that would have been painful to debug in production."),
 ("Claude", "Dark mode: the chart labels are hard to read on the gray background. Use the secondary label color and bump the font weight to medium."),
 ("Notes", "Retro notes: shipping in small slices worked well, pairing on the tricky parts saved time, and we should write the README earlier next time."),
 ("Google Chrome", "What's the difference between a session event tap and an annotated session event tap on macOS?"),
 ("Slack", "Morning! Standup in five. I'll share the dashboard numbers and the plan for the onboarding experiment."),
 ("Mail", "Hi Ashley, attaching the signed contract. Looking forward to working together, and thanks again for your patience with the paperwork."),
 ("Claude", "Summarize this thread into three decisions and the open questions, and draft a short reply that confirms the launch date."),
 ("Microsoft Outlook", "Hi Daniel, confirming our call on Thursday at two. I'll walk through the roadmap and leave time for questions from your team."),
 ("WhatsApp", "On my way, should be there in fifteen. Want me to pick up coffee?"),
 ("Xcode", "Add a doc comment explaining why this view caches the measured height, and mention the trade-off with dynamic type."),
 ("Slack", "Nice work on the new dashboard, the charts load instantly now. Can we add the weekly export next sprint?"),
 ("Calendar", "Block two hours on Friday morning for deep work on the import flow, no meetings."),
 ("Claude", "Review this pull request description for clarity and suggest a shorter title."),
 ("Mail", "Hi Megan, thanks for the intro. I'd be glad to chat about the role. Does Tuesday at eleven work for you?"),
]
# Dictations per day, today first. A busy start of the week and a quiet weekend.
per_day = [8, 7, 9, 2, 1, 6, 5]
local = dt.datetime.now().astimezone()
dates = []
for back, n in enumerate(per_day):
    if back == 0:
        # Today: spread from now back toward 9 AM.
        span = max(1.0, local.hour + local.minute / 60 - 9)
        dates += [local - dt.timedelta(hours=0.05 + span * i / n) for i in range(n)]
    else:
        day = (local - dt.timedelta(days=back)).replace(hour=9, minute=12, second=0)
        dates += [day + dt.timedelta(hours=9.5 * (n - i) / n) for i in range(n)]
def entry(d, a, t):
    words = len(t.split())
    return {"id": str(uuid.uuid4()).upper(), "date": d.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "text": t, "seconds": round(words / 140 * 60, 1), "app": a, "bundleID": apps[a]}
json.dump([entry(d, a, t) for d, (a, t) in zip(dates, texts)], open(sys.argv[1], "w"), indent=2)
