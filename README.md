# Pet Focus Bar

**World of Warcraft: Forever · Version 1.4.0**

**Make every Bite count.**

Pet Focus Bar helps hunters time Bite and Claw manually. The orange bar shows how much Focus your pet has. The lower bar counts down to the next Bite. Green means you can likely fit in a Claw without delaying Bite. Red means save your Focus. You choose when to use each ability.

By default, the addon automatically detects your **Bestial Discipline** rank and adjusts the Claw recommendation when you switch builds. Hover over the orange bar to check your rank and estimated Focus regeneration.

## Installation

1. Exit WoW. If you downloaded the GitHub ZIP, extract it and open the extracted folder.
2. Copy the inner `PetFocusBar` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Check that `PetFocusBar.toc` and `PetFocusBar.lua` sit directly inside `AddOns\PetFocusBar\`.
4. Start WoW, enable **Pet Focus Bar** in the AddOns menu, and summon your pet. For the cooldown check, put Bite on your pet’s action bar.

## Moving the bars

By default, both bars appear below the center of the screen only while you are in combat and your pet is summoned. Use /pfb always to show both bars whenever the pet is summoned, including out of combat. Use /pfb combat to restore combat-only visibility. The choice is saved per character. Hold **Shift** and drag the orange bar with the left mouse button. Both bars move together. Release the mouse button to save the position for that character.

## Reading the bars

The **orange bar** shows current and maximum Focus. The lower bar displays Bite’s remaining cooldown in seconds. Read its color and text together.

- **Green** means the addon estimates you can spend Focus on one Claw and still afford Bite when its cooldown ends.
- **Red** means hold Claw and save Focus. The bar can also stay red if the game restricts access to Focus data.
- **Claw** appears throughout the Bite countdown, even when the bar is red. Check the color before using Claw.
- **READY** means the Bite timer has expired. Check the orange bar for at least 35 Focus before using Bite.

For example, if you see `Bite 0.0 | READY` in red with 40 Focus, you have enough for Bite alone. Use Bite first.

## Bestial Discipline

Hover over the orange bar to see the rank, how it was selected and estimated Focus per second. Automatic detection checks the active talent tree at login and after talent or specialization changes. Allow a few seconds after switching builds.

- `/pfb bd` rechecks and prints the current setting.
- `/pfb bd auto` returns to automatic detection (the default).
- `/pfb bd 0` or `/pfb bd off` uses 0/2 and 5 Focus per second.
- `/pfb bd 1` uses 1/2 and 5.5 Focus per second.
- `/pfb bd 2` or `/pfb bd on` uses 2/2 and 6 Focus per second.

Manual settings persist per character across spec changes until you select auto. They only change the Claw recommendation. They never change your talents. If the tooltip shows **unknown (Fallback)**, the addon could not read your rank and uses 5 Focus per second. Try `/pfb bd` out of combat or set the rank manually.

## How the estimate works

The addon assumes Claw costs 25 Focus, Bite costs 35, and each Bestial Discipline rank adds an estimated 0.5 Focus per second to the base rate of 5. It allows a quarter-second safety margin. With 1.5 seconds or less remaining, including when Bite is ready, green requires the full 60 Focus. Different talents or other abilities spending Focus can change the outcome.

## Testing and troubleshooting

- `/pfb test` starts a 10-second display test without casting Bite. Summon your pet first and use /pfb always if testing out of combat.
- `/pfb debug` toggles pet spell ID messages in chat. Use it once, have your pet cast Bite, then run it again to turn logging off.
- `/pfb` prints the available commands.

If the test works but a real Bite does not start the timer, check that your pet knows Bite and that Bite is on the pet action bar. The addon listens for successful pet casts and also checks action bar cooldowns. The action bar check looks for the English name “Bite.”

## Credits

Created by OpenAI and Rene Sarjeant.

## License

[MIT](LICENSE)
