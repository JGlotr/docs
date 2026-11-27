# Docs

This is a brand new, flat-featured documentation system! I was growing a little frustrated with the options out there, and their limitations, so started work on my own, that... certainly does something. 

The basic premise is to have individual markdown files per thing you want to document (Kind of akin to Github's wiki system, and Otterwiki), though managed entirely by way of a CLI, and without git.  

3 commands are utilized to make this function: 

* adddoc -- Adds a document file, based on what you name it.  
* editdoc -- Edits a pre-existing document file, and saves the old copy, for version control reasons.  
* regendoc -- Regenerates every document from the markdown, handles dead links, etc.

I should probably integrate a fourth command, `deldoc`, but alas.  It doesn't bother me personally to delete a document and regenerate docs, so... we'll see.  
* deldoc -- Deletes a post.  This hasn't been implemented yet, but we'll see : )

## Oooo Features!  

Honestly, it's fairly featured when it comes to markdown.  

It supports the following: 

* H1-H6,
* **Bold**
* *Italics*
* ~~strikethrough~~
* `Inline Code`
* Multi-line code blocks
* Tables
* Unordered Lists (With Indentations)
* Links between wiki with `[[Realname]]` and `[[RealName|Alias]]`
* Links externally to the wiki with `[Display_name](Link)`

Outside or Markdown, it supports a form of version control, saving the previous version of the md file before editing.  (It's even smart and won't change anything if nothing changed!).  It will, if there have been edits, append the list of previous files to the end of the html page generated, with the timestamp of the edit, and who made it.  

## Sounds pretty cool!  But how do I install it?  

Thanks!  It's pretty easy to install, actually!  Just put all of this stuff into your web directory (By default I have this set up to be `/var/www/docs`, since I'm hosting this on Debian)  Then, edit the configuration options in `install.sh` to reflect your domain name and things of the like.

Note, if you are doing this on something other than Debian, you will have to modify things!  It should be pretty easy to figure out what things are doing what, if you so desire.  Maybe I'll port this over to NetBSD one day... one day.  

## Why is it done like this...

Yeah, I know it's pretty weird.  I have a weird tendency to like to edit things in nano and Kate, over a lot of what webpage guis have.  This is actually an extension (Albeit a very extensive one) of another project I had made for posts many moons ago, which functioned in a similar fashion.  Call me old fashioned, or whatever, but it works, and it works well!  

I also needed a system which provided me some amount of control of users and their ability to edit and add posts.  Both Otterwiki and Github lack the ability to connect to my local auth server, whereas this allows for it!  (Even if that is provided by way ssh...)

## Like what you see? 

I have a tendency to do weird stupid things with my time.  Feel free to take a look at my website!  https://jglotr.org

