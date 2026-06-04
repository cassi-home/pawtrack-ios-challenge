# PawTrack — Design Decisions

Order of execution: (writing this doc as I went)
1. Data analysis, custom decoders
2. Add unit test bundle. (lost time here, I goofed it and had to take time to fix it)
3. Update the VisitsListViewModel, add Repository
5. Set up on-disk persistence with JSONFileStore 
4. Create the VisitsListView with just data <- 2 hr mark reached; finished task and submitted.

Incomplete:
5. Add filter and sort functionality to VisitsListView
6. Create the VisitsDetailView
7. Visit Status Updates which persist
8. SwiftUI Photo picker, storage to Documents
9. Wrap UIKit camera for the most basic implementation

## Architecture
> What pattern did you use and why? What trade-offs did you consider?
MVVM. Initially I thought to go with the ViewModel having direct dependency on the NetworkClient, since this is a small app but when I thought about adding a photo picker later, I chose to add a Repository layer that can manage handling the database and the network layer as needed without that complexity living in the view model.

## Data Modeling

> How did you handle the provided data? Any issues you encountered?
The existing data model was incomplete and simple, using String values for most fields; I changed the values for the appropriate type per field and expanded the data models. 

I chose to ignore invalid entries on the basis that the server should be providing clean data and visits scheduled should be validated before being saved, and in the interest of time for this sample project.

Given the several invalid data entries in the visits.json, I decided to introduce my own decoders on the data model structs to safely ignore invalid data without crashing. I asked AI to plan these, with the full context on the errors in the data. It tried to write a generic failable decoder, which I declined in this case. Once I was satisfied I had AI write the decoders; my next step was testing the decoders. No testing existed, so I set that up, asked AI to suggest a list of unit tests that would have complete code coverage and test edge cases. 

## Data Quality
> Did you encounter any issues with the provided data? How did you handle them?
I manually examined the data and noticed that there was PII, and at least one duplicate entry, so I gave the files to AI and asked it to analyze the data for cleanliness, checking for the common pattern, possible optional values, missing values, typos, duplicates. I asked it for a report and not to change anything. This gave me the insight in what errors I should be checking the code to handle.

The pets json data was clean, but unrepresented in the app's existing data models. The visits data was inconsistent with duplicates, incorrect and missing data, including a missing address field and inverted time window. Visits also references a pet type that is not in the pets json. 

After that analysis I asked AI to plan the data models, as there were no fields I felt needed special handling (disregarding the PII for a moment). I checked the models afterwards to validate the types the AI chose.

## State Management
> How do you manage visit state transitions? Where does business logic live?
I save the decoded data to disk with a JSONFileStore; the list of daily visits is limited and so are the changes, and it's less intensive for a sample project than a relational database. In production I would use a relational database. I didn't get to it but I planned on adding a function to the enum for a method to advance the state that would only allow the user to advance to the next legal visit state. ie. 'newStatus = visit.status.advance()'

## Photo Storage
> How and where are captured photos stored? Why?
The photos live on device in the user's Documents folder - this backs up with iCloud if it's configured. This is content that the user creates that we can't reproduce unless we upload it to object storage like S3, which is not currently in the scope of this project.
This isn't ideal since for the creator, this is probably duplicating their photos app unless they clean up those photos after saving them, but the long term goal is to save them off device and only download them again if requested with an LRU cache.

## Starter Code
> Did you modify any of the provided code? What and why?
I moved the views out of the App group/PawTrackApp.swift file into their own files in a new Views group.  I rewrote the VisitsListViewModel to use SwiftUI's @Observable, since the project is targeting iOS17, and I replaced the delegate pattern with async/await. I left the polling in place for the sample app although I would not keep that in production.
I provided AI with the existing code, my criteria for change (update delegate pattern to async/await, introduce a scheduler so that polling can be deterministic in testing, extract networking logic to a Repository, and validate that the isLoading logic is accurate, add tests). After some iteration over the plan where I made some revisions, I had AI implement it.

## What I'd Do With More Time
> If this were a real project, what would you add or change next?
BLOCKING ISSUES NOT ADDRESSED IN SAMPLE PROJECT:
- PII found in data (address, phone number). I would not ship this app until I saw encrypted or masked fields.
- I left it for now, but I would not ship with polling for updates. I would suggest we set up Server Side Events for updates.
- The current implementation of the JSONStore, which is a standin for a relational database, could have silent data loss.
- Decide how to handle duplicate visits. A relational database would have prevented it being added, but the JSONStore does not.

If this were a real project I would handle incomplete and invalid data with logging and alerting the client who scheduled the visit that something was wrong and they may not receive a visit until it is corrected. Preferrably there would have been data validation at the time of entry that would have prevented bad data to begin with.