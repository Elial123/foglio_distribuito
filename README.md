# Mini foglio di calcolo distribuito

Esempio didattico Erlang/OTP: tre nodi locali (`foglio1`, `foglio2` e
`foglio3`) memorizzano celle diverse. Le formule leggono anche celle sugli
altri nodi e vengono ricalcolate a ogni lettura.

## Avvio con WSL (Ubuntu)

Installa Erlang/OTP e rebar3 dentro Ubuntu, non soltanto in Windows:

```bash
sudo apt update
sudo apt install erlang rebar3
```

In PowerShell, spostati nella cartella del progetto e apri Ubuntu. Il percorso
qui sotto e' un esempio della macchina dello sviluppatore: sostituiscilo con
la cartella in cui hai clonato il progetto. In alternativa, apri PowerShell
direttamente nella cartella del progetto e salta il comando `Set-Location`.

```powershell
Set-Location C:\Users\elial\Projects\foglio_distribuito
wsl -d Ubuntu
```

Nel terminale Ubuntu avvia la shell Erlang:

```bash
bash avvia.sh
```

Non e' necessario modificare gli script: `avvia.sh` trova la cartella del
progetto in base alla propria posizione.

Lo script usa `_build/wsl` per separare i file compilati in WSL da quelli
compilati su Windows: versioni diverse di Erlang possono produrre file BEAM
incompatibili. Per eseguire rebar3 direttamente in WSL, usa la stessa
directory tramite `REBAR_BASE_DIR=_build/wsl`.

Attendi il messaggio `Tre nodi pronti` prima di inserire comandi. Per uscire
digita `q().`: lo script termina anche gli altri due nodi. Non avviare
contemporaneamente due copie del progetto nella stessa distribuzione WSL.

## Avvio su Windows

Servono Erlang/OTP e rebar3. Apri PowerShell nella cartella del progetto e lancia:

```powershell
powershell -ExecutionPolicy Bypass -File .\avvia.ps1
```

Lo script compila il progetto, avvia due nodi in background e apre la shell
Erlang del primo. Le tre istanze devono poter comunicare sulla macchina locale.
Non avviare contemporaneamente due copie del progetto: usano gli stessi nomi.
Per uscire digita `q().` nella shell: lo script chiude anche gli altri due nodi.

## Esempio nella shell Erlang

Ogni comando termina con un punto:

```erlang
foglio:set("A1", 10).
foglio:set("B1", 5).
foglio:set("C1", {add, "A1", "B1"}).
foglio:get("C1").
% {ok,15}
foglio:set("A1", 20).
foglio:get("C1").
% {ok,25}
foglio:owner("C1").
foglio:nodes().
```

Gli indirizzi hanno lettere maiuscole e numero di riga positivo, ad esempio
`"A1"` o `"AA23"`. I valori sono numeri oppure formule
`{add, Cella1, Cella2}`, `{sub, Cella1, Cella2}` e
`{mul, Cella1, Cella2}`. Le celle vuote, i riferimenti circolari, i valori
non validi e i nodi non disponibili restituiscono `{error, Motivo}`.

## Verifiche

```powershell
rebar3 eunit
powershell -ExecutionPolicy Bypass -File .\avvia.ps1 -Verifica
```

Il primo comando avvia i tests.
Il secondo avvia tre nodi e controlla distribuzione, formule,
aggiornamenti, cicli e indisponibilita di un nodo.

Su WSL, esegui invece:

```bash
REBAR_BASE_DIR=_build/wsl rebar3 eunit
bash avvia.sh --verifica
```

## Limiti

E un prototipo in memoria: chiudendo o riavviando un nodo si perdono le sue
celle. Non ci sono replica, persistenza, interfaccia grafica o transazioni:
letture durante modifiche concorrenti possono vedere valori di momenti
diversi. La distribuzione qui e solo locale; l'uso tra macchine richiede
configurazione di rete e sicurezza appropriata.
