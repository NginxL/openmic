# Writes sample transcripts for README screenshots. Usage: python3 sample-history.py <history.json>
import json, sys, uuid, datetime as dt
now = dt.datetime.now(dt.timezone.utc)
apps = {"Slack":"com.tinyspeck.slackmacgap","Notes":"com.apple.Notes","Mail":"com.apple.mail","Google Chrome":"com.google.Chrome","Messages":"com.apple.MobileSMS"}
rows = [
 (0.02,"Slack","Pushed the fix for the login redirect. Can someone review the PR before standup? It only touches the auth middleware.",9),
 (0.4,"Mail","Hi Sarah, thanks for the quick turnaround on the proposal. I reviewed the timeline and it works for us. Let's lock in the kickoff for Monday at ten.",14),
 (1.1,"Notes","Ideas for the weekend: finish the onboarding flow, write tests for the sync engine, and clean up the settings screen so the toggles line up.",12),
 (2.5,"Google Chrome","How do I configure a Swift package to build a universal binary for both Apple Silicon and Intel Macs?",8),
 (3.3,"Messages","Running ten minutes late, grab us a table by the window if you get there first.",6),
 (5.2,"Slack","Quick update on the release: all tests pass, the changelog is ready, and I will tag the build after lunch.",9),
 (6.0,"Notes","The menu bar panel should show today's words first, then the weekly chart, then recent transcripts.",8),
 (8.0,"Mail","Following up on last week's call. Attached are the revised numbers. Let me know if anything looks off before Friday.",10),
 (26,"Slack","Deploy finished. Monitoring looks clean, error rate is flat, and latency dropped by about twenty percent.",8),
 (28,"Notes","Grocery list: oat milk, coffee beans, spinach, eggs, and something for dinner on Thursday.",7),
 (50,"Google Chrome","Best practices for storing app preferences in SwiftUI with AppStorage and UserDefaults.",6),
 (52,"Slack","Can we move the design review to three? The prototype needs one more pass on the empty states.",7),
 (75,"Mail","Hi team, a reminder that the office is closed on Friday. Enjoy the long weekend.",6),
 (98,"Notes","Talk outline: why dictation beats typing for long thoughts, how the bridge works, and a live demo.",8),
 (100,"Messages","Happy birthday! Hope the day is great, dinner is on me next week.",5),
 (122,"Slack","Merged. Thanks for catching the race condition in the cancel path.",5),
 (146,"Notes","Retro notes: shipping in small slices worked well, and we should write the README earlier next time.",8),
]
json.dump([{"id":str(uuid.uuid4()).upper(),"date":(now-dt.timedelta(hours=h)).strftime("%Y-%m-%dT%H:%M:%SZ"),"text":t,"seconds":float(s),"app":a,"bundleID":apps[a]} for h,a,t,s in rows],open(sys.argv[1],"w"),indent=2)
