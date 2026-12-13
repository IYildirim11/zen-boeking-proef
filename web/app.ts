// Validatie in de browser; dezelfde regels als api/boeking.py (de server blijft leidend).
type Veld = "naam" | "email" | "les" | "aantal";
type Fouten = Partial<Record<Veld, string>>;

const LESSEN = new Set(["ochtend", "middag", "avond"]);
const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

function valideer(data: Record<Veld, string>): Fouten {
  const fouten: Fouten = {};
  const naam = data.naam.trim();
  if (naam.length === 0 || naam.length > 80) fouten.naam = "Vul je naam in (maximaal 80 tekens).";
  if (!EMAIL.test(data.email.trim())) fouten.email = "Vul een geldig e-mailadres in.";
  if (!LESSEN.has(data.les)) fouten.les = "Kies een bestaande les.";
  if (!/^[1-8]$/.test(data.aantal.trim())) fouten.aantal = "Kies 1 tot 8 personen.";
  return fouten;
}

const VOLGORDE = ["les", "naam", "email", "aantal"] as const;

// Alle invoerelementen van een veld (bij de les zijn dat drie keuzerondjes).
function elementenVan(form: HTMLFormElement, veld: Veld): HTMLElement[] {
  return Array.from(form.querySelectorAll<HTMLElement>(`[name="${veld}"]`));
}

function toon(form: HTMLFormElement, fouten: Fouten): void {
  VOLGORDE.forEach((veld) => {
    const melding = document.getElementById(`fout-${veld}`);
    if (melding) melding.textContent = fouten[veld] ?? "";
    elementenVan(form, veld).forEach((el) => el.setAttribute("aria-invalid", fouten[veld] ? "true" : "false"));
  });
}

function eersteFoutveld(form: HTMLFormElement, fouten: Fouten): HTMLElement | undefined {
  const veld = VOLGORDE.find((v) => fouten[v]);
  return veld ? elementenVan(form, veld)[0] : undefined;
}

const form = document.getElementById("boeking");
if (form instanceof HTMLFormElement) {
  form.addEventListener("submit", (gebeurtenis) => {
    gebeurtenis.preventDefault();
    const gegevens = new FormData(form);
    const data: Record<Veld, string> = {
      naam: String(gegevens.get("naam") ?? ""),
      email: String(gegevens.get("email") ?? ""),
      les: String(gegevens.get("les") ?? ""),
      aantal: String(gegevens.get("aantal") ?? ""),
    };
    const fouten = valideer(data);
    toon(form, fouten);
    const bevestiging = document.getElementById("bevestiging");
    // Testversie zonder server: beloof geen boeking die niet bestaat.
    if (bevestiging) {
      bevestiging.textContent = Object.keys(fouten).length === 0
        ? "Alles is goed ingevuld. Dit is een testversie: er is nog niets geboekt of verstuurd."
        : "";
    }
    eersteFoutveld(form, fouten)?.focus();
  });
}
