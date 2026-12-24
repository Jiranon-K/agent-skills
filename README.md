<p align="center">
  <img src="docs/assets/hero.webp" alt="agent-skills, Loop Engineering. Six young anime programmers and scientists crowd around a messy lab bench and cheer as an experiment puffs out a smoke ring." width="100%">
</p>

<p align="center">
  <b>Give it a ticket. Get back a tested merge request.</b><br>
  My Claude Code setup, with a crew of agents that does the work in between.
</p>

<p align="center">
  <a href="#install"><img src="docs/assets/button-install.webp" alt="Install" width="250"></a>
  <a href="#how-the-loop-works"><img src="docs/assets/button-loop.webp" alt="See the Loop" width="250"></a>
</p>

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-triage.webp" alt="A woman with orange hair and headphones sorts index cards" width="100%"><br>
      <b>Dispatcher</b><br>
      <sub>Sorts your cards</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-design.webp" alt="A man in a cardigan draws a blueprint" width="100%"><br>
      <b>Architect</b><br>
      <sub>Writes the spec</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-check.webp" alt="A woman with round glasses checks a blueprint with a magnifying glass" width="100%"><br>
      <b>Inspector</b><br>
      <sub>Hunts for holes in the design</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-work.webp" alt="A man in a mint hoodie solders a small robot" width="100%"><br>
      <b>Builder</b><br>
      <sub>Writes the code</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-verify.webp" alt="A woman with lilac hair pours a flask" width="100%"><br>
      <b>Scientist</b><br>
      <sub>Tests every criterion</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-merge.webp" alt="A man with a sky-blue coat presses a big stamp" width="100%"><br>
      <b>Captain: you</b><br>
      <sub>Approves and merges</sub>
    </td>
  </tr>
</table>

<a name="how-the-loop-works"></a>

<h2><img src="docs/assets/heading-loop.webp" alt="How the Loop works" width="100%"></h2>

<p align="center"><img src="docs/assets/flow.webp" alt="You start a round with /jk-loop:start. jk-loop:triage sorts the cards. A card with no spec goes to jk-loop:design, and you approve the spec with /jk-loop:design-review. A card with an approved spec goes to jk-loop:work, which opens the MR. loop-verifier tests it. A FAIL goes back to jk-loop:work. After a PASS you merge with /jk-loop:merge-approved. Every session that ends calls loop-next, which starts the next round." width="100%"></p>

<p align="center">Coral cards are yours. The crew does the rest. <a href="docs/guide.md#how-the-loop-works">Read each step</a></p>

<a name="install"></a>

<h2><img src="docs/assets/heading-install.webp" alt="Install" width="100%"></h2>

```bash
git clone https://github.com/Jiranon-K/agent-skills.git ~/Home/agent-skills
~/Home/agent-skills/scripts/install.sh --dry-run
~/Home/agent-skills/scripts/install.sh
```

Then open Claude Code and type `/jk-loop:setup`. It asks for your own values, because every name in this repo is an example. macOS, Linux or WSL2. <a href="docs/guide.md#install">More about installing</a>

<a name="what-keeps-it-safe"></a>

<h2><img src="docs/assets/heading-safe.webp" alt="What keeps it safe" width="100%"></h2>

<table>
  <tr>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/safe-design.webp" alt="The Inspector takes the Architect's blueprint to study it" width="100%"><br>
      <b>Nobody approves their own design</b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/safe-verdict.webp" alt="The Scientist puts a check mark on one sealed jar" width="100%"><br>
      <b>One verdict, one patch</b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/safe-merge.webp" alt="The Captain holds a brass key at a vault door" width="100%"><br>
      <b>Only you merge</b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/safe-secret.webp" alt="The Dispatcher hugs a locked chest, finger on her lips" width="100%"><br>
      <b>Secrets stay secret</b>
    </td>
  </tr>
</table>

<p align="center"><a href="docs/guide.md#what-keeps-it-safe">How each rule is enforced</a></p>

<a name="what-is-inside"></a>

<h2><img src="docs/assets/heading-inside.webp" alt="What is inside" width="100%"></h2>

<table>
  <tr>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/inside-skills.webp" alt="A stack of lab handbooks" width="100%"><br>
      <b><a href="docs/guide.md#all-23-skills">23 skills</a></b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/inside-agents.webp" alt="Five small robots with tools" width="100%"><br>
      <b><a href="docs/guide.md#all-14-agents">14 agents</a></b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/inside-loop.webp" alt="A glass tube bent into a loop with cards riding in it" width="100%"><br>
      <b><a href="docs/guide.md#all-34-loop-scripts">34 Loop scripts</a></b>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/assets/inside-plugins.webp" alt="A cat-shaped power strip with colorful plugs" width="100%"><br>
      <b><a href="plugins.md">9 plugins</a></b>
    </td>
  </tr>
</table>

<p align="center">
  <a href="docs/guide.md">Guide</a> ·
  <a href="docs/guide.md#questions">Questions</a> ·
  <a href="docs/assets/mascots.md">How the pictures are made</a> ·
  <a href="LICENSE">MIT license</a> ·
  <a href="THIRD_PARTY_NOTICES.md">Notices</a>
</p>
