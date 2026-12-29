# Lenora academic catalogue import guide

All files can be CSV (UTF-8, with a header row) or JSON arrays. Select **Admin Dashboard → Bulk Academic Data Import** and import one entity type at a time.

## Import order

1. Institutions — **University Catalogue & Bulk Upload**
2. Faculties
3. Departments
4. Programmes
5. Programme levels
6. Academic terms
7. Courses
8. Admission requirements — entered in **Admission Requirements & Cut-offs**

The importer resolves parent records by their names. Import parent records first. Name matching is case-insensitive but otherwise exact. Imported academic structure rows are unpublished drafts. Verify official information before publishing.

## CSV columns

The column order is strict. Include the header row exactly as shown.

### Faculties
```csv
institutionName,name,description,sortOrder
"Federal University of Technology, Akure","School of Electrical System Engineering","Official faculty name",1
```

### Departments
```csv
institutionName,facultyName,name,description,sortOrder
"Federal University of Technology, Akure","School of Electrical System Engineering","Information and Communication Technology","Official department name",1
```

### Programmes
```csv
institutionName,departmentName,name,slug,qualification,programmeCode,durationYears
"Federal University of Technology, Akure","Information and Communication Technology","Bachelor of Engineering in Information and Communication Technology",bachelor-of-engineering-in-information-and-communication-technology,B.Eng.,,5
```

### Programme levels
```csv
institutionName,programmeName,label,levelCode,sortOrder
"Federal University of Technology, Akure","Bachelor of Engineering in Information and Communication Technology","100 Level",100L,1
```

### Academic terms
```csv
institutionName,name,academicYear,termIndex,startsOn,endsOn
"Federal University of Technology, Akure",First Semester,2026/2027,1,,
```

### Courses
```csv
institutionName,programmeName,levelLabel,termName,academicYear,courseCode,title,description,creditUnits
"Federal University of Technology, Akure","Bachelor of Engineering in Information and Communication Technology","100 Level","First Semester",2026/2027,ICT101,"Introduction to ICT",,2
```

## Institution catalogue CSV

The institution importer accepts these columns. `shortName`, `state`, `officialWebsite`, `yearEstablished` and `sourceUrl` are optional; use an empty value when unknown:

```csv
name,shortName,type,state,country,isActive,ownershipType,officialWebsite,yearEstablished,sourceUrl
"Federal University of Technology, Akure",FUTA,university,Ondo,Nigeria,true,federal,https://www.futa.edu.ng,1981,https://enuc.nuc.edu.ng/nus
```

Allowed ownership values: `federal`, `state`, `private`, `other`. Institution imports are saved as drafts. Do not mark an institution verified unless its status and official details have been checked against the NUC directory or its official website.

## Admission data quality

- Record the admission session for every requirement and cut-off.
- Keep general JAMB minimums separate from programme departmental cut-offs and screening aggregates.
- Historical cut-offs are not promises or guaranteed current admission thresholds.
- Add the official source URL and source name.
- Only publish records whose source and values have been verified.
- Leave unknown requirements blank rather than guessing.
