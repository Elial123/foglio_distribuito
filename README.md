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

Nel terminale Ubuntu avvia le shell Erlang (serve Windows Terminal):

```bash
bash avvia.sh
```

Non e' necessario modificare gli script: `avvia.sh` trova la cartella del
progetto in base alla propria posizione.

Lo script usa `_build/wsl` per separare i file compilati in WSL da quelli
compilati su Windows: versioni diverse di Erlang possono produrre file BEAM
incompatibili. Per eseguire rebar3 direttamente in WSL, usa la stessa
directory tramite `REBAR_BASE_DIR=_build/wsl`.

Ogni nodo cerca gli altri in background e riprova se non sono disponibili.
La shell e' subito utilizzabile, ma le celle sui nodi mancanti non sono
accessibili. Attendi `Tre nodi pronti` per usare tutte le celle. Lo script apre
una finestra Windows Terminal per ogni nodo e termina; i nodi rimangono attivi
indipendentemente. Per fermarli, digita `q().` in ciascuna shell. Non avviare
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
aggiornamenti, cicli, riavvio dello store e indisponibilita di un nodo.

Su WSL, esegui invece:

```bash
REBAR_BASE_DIR=_build/wsl rebar3 eunit
bash avvia.sh --verifica
```

### Riavvio automatico su WSL

Se una VM Erlang termina in modo inatteso, `heart` riavvia quel nodo in una
nuova finestra. Il nodo riavvia il proprio archivio e cerca gli altri
automaticamente. L'avvio interattivo usa il cookie standard `~/.erlang.cookie`,
condiviso dai nodi Erlang dello stesso utente; `--verifica` non usa `heart`.

L'archivio e' ancora in memoria: il riavvio non recupera le celle perse.
In caso di crash dello store, un monitor temporaneo lo riavvia senza fermare
la VM; un arresto normale dello store non viene riavviato.
Inoltre `heart` non riavvia un singolo processo Erlang e non riavvia WSL o
il computer. Una chiusura ordinata con `q().` non riavvia il nodo.

## Limiti

E un prototipo in memoria: chiudendo o riavviando un nodo si perdono le sue
celle. Non ci sono replica, persistenza, interfaccia grafica o transazioni:
letture durante modifiche concorrenti possono vedere valori di momenti
diversi. La distribuzione qui e solo locale; l'uso tra macchine richiede
configurazione di rete e sicurezza appropriata.
