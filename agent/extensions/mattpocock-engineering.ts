import { homedir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const engineeringSkills = join(
  homedir(),
  ".pi/skills/mattpocock-skills/skills/engineering",
);

export default function (pi: ExtensionAPI) {
  pi.on("resources_discover", () => ({
    skillPaths: [engineeringSkills],
  }));
}
