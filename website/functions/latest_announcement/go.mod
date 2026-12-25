module latest_announcement

go 1.23

require github.com/shaunsauve/freeloadr/sdk v0.0.0

// Local sdk (v0.0.0, unpublished). Assumes freeloadr and sigdetect are
// sibling checkouts under the same parent (e.g. ~/src/). The freeloadr build
// pipeline compiles this dir with GOWORK=off, resolving the replace relative
// to this go.mod — four levels up from website/functions/latest_announcement,
// which is where the sigdetect checkout puts it. The sibling onyx-tasks
// function sits one directory deeper in its own tree, so it needs seven; a
// relative path is a property of where the file lives, not of the project.
replace github.com/shaunsauve/freeloadr/sdk => ../../../../freeloadr/sdk
