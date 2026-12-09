# Instalacja DCS-6100LH Local Panel 0.1.0

Ta paczka zawiera gotowy panel MIPS, jego kod źródłowy, instalator i narzędzia. Nie zawiera firmware D-Link ani danych konkretnej kamery. Angielska dokumentacja: [README.md](README.md).

## 1. Przygotowanie

Potrzebujesz kamery DCS-6100LH, adaptera USB–UART z logiką 3,3 V, terminala, komputera z Pythonem 3 oraz zaufanej sieci LAN. Kamera powinna już łączyć się z docelową siecią Wi-Fi 2,4 GHz WPA2. Dokładna wersja firmware testowanego egzemplarza nie została ustalona; inne rewizje nie są potwierdzone. Nie instaluj bez możliwości odzyskania dostępu przez UART.

Rozpakuj ZIP. Wszystkie polecenia komputerowe wykonuj w katalogu zawierającym `prepare_private.py`. Kompilacja nie jest potrzebna: gotowy plik `panel` jest w paczce.

## 2. UART i root

Odłącz zasilanie przed lutowaniem. Przy trzech małych otworach obok micro-USB kolejność opisana upstream, licząc od gniazda USB, to **GND → TX kamery → RX kamery**. GND adaptera połącz z GND, RX adaptera z TX kamery, a TX adaptera z RX kamery. Kamera ma własne zasilanie; **VCC adaptera pozostaje niepodłączone**. Sprawdź zgodność swojej płytki z opisem i zdjęciami, zanim cokolwiek podłączysz.

Ustaw terminal na **115200, 8N1, bez kontroli przepływu**. Uzyskaj powłokę root metodą odpowiednią dla swojego egzemplarza. Źródło lokalizacji pinów, linki do oryginalnych zdjęć oraz rozróżnienie haseł opisuje [sekcja UART w README](README.md#1-connect-and-obtain-root-access). Nie ma wspólnego hasła dla wszystkich urządzeń; dane panelu, RTSP i roota są oddzielne.

## 3. Prywatna kopia przed instalacją

W konsoli kamery sprawdź układ pamięci:

```sh
cat /proc/mtd
mount
```

Na testowanej kamerze `/dev/mtd0ro` obejmował pełne 16 MiB. Dopiero po potwierdzeniu zgodności odczytaj sumę i udostępnij jednorazowy odczyt:

```sh
md5sum /dev/mtd0ro
nc -l -p 19001 < /dev/mtd0ro
```

Na komputerze uruchom:

```sh
python capture_backup.py
```

Podaj prywatnie adres kamery, port 19001 i odczytaną sumę. Narzędzie wymaga rozmiaru 16 MiB i zgodności MD5. Dla innego układu nie używaj go bez dostosowania procedury. Zachowaj też prywatną kopię konfiguracji oraz oryginalnych skryptów przed ich edycją. Sprawdź zakończenie nasłuchu po transferze. Kopia flash zawiera sekrety: nie dodawaj jej do repozytorium.

## 4. Utworzenie prywatnej paczki

Na komputerze:

```sh
python prepare_private.py
```

Wpisz lokalnie wybrany login i hasło panelu oraz aktualne SSID i hasło WPA2. Powstanie `private-device/panel-install.tar.gz`. To archiwum zawiera sekrety i nie jest paczką do publicznego udostępniania.

## 5. Transfer przez LAN, sterowany z UART

Jeśli kamera ma działający `curl`, można pobrać pliki z tymczasowego serwera na komputerze. Utwórz **oddzielny katalog transferowy**, umieść w nim wyłącznie `install.sh` i prywatny `panel-install.tar.gz`. Nie udostępniaj katalogu z kopiami flash ani całego projektu. W tym katalogu uruchom, zastępując `PC_IP` swoim adresem LAN:

```sh
python -m http.server 8000 --bind PC_IP
```

Ogranicz dostęp zaporą do zaufanej sieci. Transfer HTTP nie jest szyfrowany. W konsoli UART kamery, również po zastąpieniu `PC_IP`:

```sh
curl --fail --max-time 60 http://PC_IP:8000/install.sh -o /tmp/install.sh
curl --fail --max-time 60 http://PC_IP:8000/panel-install.tar.gz -o /tmp/panel-install.tar.gz
md5sum /tmp/install.sh /tmp/panel-install.tar.gz
```

Porównaj rozmiary i sumy z plikami na komputerze. W PowerShell sumę można uzyskać przez `Get-FileHash -Algorithm MD5 <PLIK>`. Zatrzymaj serwer komputerowy po transferze (`Ctrl+C`). Przy braku sieci zastosuj inną zweryfikowaną metodę transferu; nie wklejaj długiego archiwum Base64 w pojedynczym wierszu UART.

## 6. Instalacja i pierwsze uruchomienie

Przeczytaj `install.sh`, a następnie jako root na kamerze wykonaj:

```sh
sh /tmp/install.sh /tmp/panel-install.tar.gz
```

Instalator zapisuje kopię `/mnt/mtd/boot.sh.before-local-panel`, dodaje start panelu i uruchamia serwer. Odmawia nadpisania istniejącej instalacji, swojej kopii skryptu lub rozpoznanej starszej modyfikacji `local-wifi.sh`; w takim przypadku porównaj zmiany ręcznie.

Otwórz `http://CAMERA_IP:8081/` i użyj danych wybranych w kroku 4. Pozostaw UART dostępny przy pierwszym restarcie i sprawdzeniu sieci. Usuń z kamery tymczasową prywatną paczkę po udanej instalacji i zachowaj jej kopię wyłącznie prywatnie. Ogólny instalator nie był sprawdzany na drugim egzemplarzu kamery.

## 7. Odcięcie chmury jest osobnym krokiem

Instalator nie wyłącza mydlink. Na testowanym urządzeniu wykonano kopię `/mydlink/mydlink_watchdog.sh` i dodano `exit 0` bezpośrednio po jego linii `#!/bin/sh`. Przed zmianą zachowaj oryginał poza plikiem edytowanym; nie nadpisuj istniejącej kopii. Szczegóły: [opis społeczności](https://github.com/mouldybread/DCS-6100LH/issues/8).

Dodatkowo zablokuj kamerze WAN na routerze, pozostawiając dostęp z LAN. Stan agentów w panelu nie dowodzi braku całego ruchu internetowego. Nie wystawiaj portów panelu, RTSP ani Telnetu do internetu.

## 8. Obraz i ustawienia

Adres strumienia jest w zakładce Overview/Podgląd:

```text
rtsp://CAMERA_IP:554/live/profile.0/video
```

W VLC użyj otwierania strumienia sieciowego i transportu TCP. W Home Assistant użyj Generic Camera z tym adresem, danymi RTSP kamery i transportem TCP, jeśli jest dostępny. Login i hasło panelu nie zmieniają danych RTSP. Panel nie zawiera odtwarzacza wideo.

Settings/Ustawienia pozwala zmienić Wi-Fi, nazwę i czas. Zmiana Wi-Fi lub nazwy DHCP może przerwać dostęp i zmienić adres IP; sprawdź dzierżawy routera. Czas trzeba ustawić ponownie po restarcie. Nakładki są obsługiwane tylko dla zgodnego pliku aplikacji wskazanego w README.

## 9. Aktualizacja i odzyskiwanie

Do **pierwszej instalacji** służy prywatna paczka z kroku 4. Do **kolejnych aktualizacji** służy publiczny `panel-update-0.1.0.tar.gz` dołączony do tego projektu. W Administration/Administracja wybierz aktualizację panelu, wskaż plik, zatwierdź i poczekaj na zakończenie. Limit wynosi 128 KiB. Nie wyłączaj zasilania.

Alternatywnie po przesłaniu aktualizacji do kamery:

```sh
sh /mnt/mtd/local-panel/update.sh /tmp/panel-update-0.1.0.tar.gz
```

Wycofanie poprzedniego kodu z konsoli root:

```sh
sh /mnt/mtd/local-panel/update.sh --rollback
```

Reset wyłącznie początkowych danych panelu:

```sh
sh /mnt/mtd/local-panel/control.sh reset-panel-credentials --confirm
```

UART działa niezależnie od przełącznika Telnetu. Telnet na porcie 23 można włączyć w panelu; nie szyfruje transmisji i wymaga danych roota. SSH nie jest dostarczane.

## 10. Wyłączenie panelu i powrót do poprzedniego startu

Dla instalacji wykonanej dołączonym instalatorem:

```sh
cp -p /mnt/mtd/boot.sh.before-local-panel /mnt/mtd/boot.sh
sync
/sbin/reboot
```

Przywraca poprzedni start i zachowanie Wi-Fi; poprzednia sieć musi być dostępna. Pliki panelu pozostają w pamięci. Zmiany skryptu mydlink i blokadę routera cofa się osobno, korzystając z własnej oryginalnej kopii. Projekt nie dostarcza automatycznego odtwarzania całego firmware z kopii flash.

## Licencja i publikacja

Nasz kod i dokumentacja: [MIT](LICENSE); firmware producenta i narzędzia zewnętrzne zachowują własne licencje. Publikuj tę publiczną paczkę, bez katalogu `private-device/`, konfiguracji, haseł, logów i kopii flash. Sumy w `SHA256SUMS.txt` służą kontroli integralności, nie są podpisem autora.
