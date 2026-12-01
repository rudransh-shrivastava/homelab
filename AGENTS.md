Do not start, stop, edit, restart or build ANY running containers, images or anything related to docker.
The user will apply terraform configuration, restart docker containers, stop or start them on its own.
Do not run these commands as they risk breaking production.
Do not run make targets as they can alter state of docker.

You are allowed to edit the code, but you must have the user to review it.
Also, suggest commands to deploy / edit the affected component to the user, so the user can do it. But do not do it yourself.

Before making any change, read docker-compose, and a few components to get an idea of consistency. And keep changes consistent.
All apps are tailscale ONLY unless user explicitly says they're public.

Do not add dumb comments in the configuration or code. Unless the user asks for it. Only add necessary documentation when required.
For example, setup docs, or things that must be kept in mind that area critical. do not write a sloppy readme that nobody reads. they're for humans.

comments in the code are acceptable ONLY if they explain WHY the code is there, not what its doing.
And they're okay only when the code looks odd, or if the user may forget why the code is there. 


NEVER suggest git commands unless the user asks for it, state management is our of your scope.
