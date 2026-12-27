export function Manifest() {
  return (
    <section id="arme" className="pin" style={{ "--length": "260svh" } as React.CSSProperties}>
      <div className="pinned flex flex-col justify-between py-24">
        <h2 className="display behind shell text-huge" aria-label="Ton téléphone est l'arme">
          <span aria-hidden="true">
            <span className="block"><span data-word>Ton</span> <span data-word>téléphone</span></span>
          </span>
        </h2>
        <p aria-hidden="true" className="display behind shell text-right text-huge">
          <span data-word>est</span> <span data-word>l&apos;arme</span>
        </p>
      </div>
    </section>
  );
}
