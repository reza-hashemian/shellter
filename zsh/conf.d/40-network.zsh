# Networking toolbox.
# All of this is standard sysadmin/diagnostic tooling against hosts you control.

# --- addresses -------------------------------------------------------------
alias ips="ip -br -c addr"                       # one line per iface, colored
alias ip4="ip -4 -br addr"
alias ip6="ip -6 -br addr"
alias iproute='ip -c route'
alias iflink='ip -br -c link'
alias arpt='ip neigh show'                       # arp table

# public IP (v4/v6) — several fallbacks so it works behind odd DNS
myip()  { curl -fsS --max-time 5 https://ifconfig.me || curl -fsS --max-time 5 https://api.ipify.org; echo; }
myip6() { curl -fsS --max-time 5 -6 https://ifconfig.co || echo "no ipv6"; }
localip() { ip -4 -br addr | awk '$1!="lo" {print $1": "$3}'; }

# geo/ASN lookup for an IP (defaults to yours)
ipinfo() { curl -fsS "https://ipinfo.io/${1:-}/json" | jq . 2>/dev/null || curl -fsS "https://ipinfo.io/${1:-}"; }

# --- ports / sockets -------------------------------------------------------
alias ports='ss -tulpn'
alias listen='ss -tlnp'
alias estab='ss -tnp state established'
alias sockstat='ss -s'
# who is connected to me, grouped by remote IP
conns() { ss -tn state established | awk 'NR>1 {split($4,a,":"); print a[1]}' | sort | uniq -c | sort -rn; }

# --- dns -------------------------------------------------------------------
alias dnsflush='sudo resolvectl flush-caches 2>/dev/null || sudo systemd-resolve --flush-caches'
alias dnsstat='resolvectl status'
dig1()   { dig +short "$@"; }                    # just the answer
digall() { dig +nocmd "$1" ANY +multiline +noall +answer; }
# full record sweep for a domain
dnsx() {
  local d=${1:?usage: dnsx domain} t r nl=$'\n'
  for t in A AAAA CNAME MX NS TXT SOA; do
    r=$(dig +short "$d" "$t" 2>/dev/null)
    [[ -z $r ]] && continue
    printf '\033[1;36m%-6s\033[0m %s\n' "$t" "${r//$nl/$nl       }"
  done
}
# reverse lookup
rdns() { dig +short -x "$1"; }
# check propagation across public resolvers
dnsprop() {
  local d=${1:?usage: dnsprop domain}
  for s in 1.1.1.1 8.8.8.8 9.9.9.9 208.67.222.222; do
    printf '%-16s %s\n' "$s" "$(dig +short "@$s" "$d" | tr '\n' ' ')"
  done
}

# --- reachability ----------------------------------------------------------
alias pg='ping -c 4'           # `p` is project-jump (30-dev.zsh)
alias pg6='ping6 -c 4'
alias mtr='mtr -rwc 20'                          # report mode, wide, 20 pings
alias tracer='traceroute -In'
# is host:port open? (no extra tooling needed)
tcping() {
  local h=${1:?usage: tcping host port [timeout]} p=${2:?} t=${3:-3}
  if timeout "$t" bash -c "</dev/tcp/$h/$p" 2>/dev/null; then
    echo "✔ $h:$p open"
  else
    echo "✘ $h:$p closed/filtered"; return 1
  fi
}
# scan a port range on one host without nmap
portscan() {
  local h=${1:?usage: portscan host [start] [end]} s=${2:-1} e=${3:-1024}
  for ((port=s; port<=e; port++)); do
    (timeout 0.3 bash -c "</dev/tcp/$h/$port" 2>/dev/null && echo "open: $port") &
  done; wait
}

# --- http ------------------------------------------------------------------
alias headers='curl -sSIL'                       # follow redirects, headers only
alias curljson='curl -sS -H "Content-Type: application/json"'
# timing breakdown of a request — dns/connect/tls/ttfb/total
curltime() {
  curl -w '\n  dns:      %{time_namelookup}s\n  connect:  %{time_connect}s\n  tls:      %{time_appconnect}s\n  ttfb:     %{time_starttransfer}s\n  total:    %{time_total}s\n  code:     %{http_code}\n  size:     %{size_download} bytes\n' \
       -o /dev/null -sS "$@"
}
# follow the whole redirect chain
redirects() { curl -sSIL -o /dev/null -w '%{url_effective} → %{http_code}\n' "$1"; }

# --- tls -------------------------------------------------------------------
# certificate summary: issuer, subject, validity, SANs
certinfo() {
  local hp=${1:?usage: certinfo host[:port]}
  [[ $hp == *:* ]] || hp="$hp:443"
  echo | openssl s_client -connect "$hp" -servername "${hp%%:*}" 2>/dev/null \
    | openssl x509 -noout -issuer -subject -dates -ext subjectAltName
}
# days until a cert expires
certdays() {
  local hp=${1:?usage: certdays host[:port]}
  [[ $hp == *:* ]] || hp="$hp:443"
  local end; end=$(echo | openssl s_client -connect "$hp" -servername "${hp%%:*}" 2>/dev/null \
    | openssl x509 -noout -enddate | cut -d= -f2)
  echo "$(( ( $(date -d "$end" +%s) - $(date +%s) ) / 86400 )) days (until $end)"
}

# --- capture / monitoring --------------------------------------------------
# tcpdump on an interface, human-readable (needs root)
sniff() { sudo tcpdump -i "${1:-any}" -nn -v "${@:2}"; }
# live bandwidth per process/iface if the tools exist
(( $+commands[iftop]  )) && alias bw='sudo iftop -nNP'
(( $+commands[nethogs] )) && alias bwproc='sudo nethogs'
(( $+commands[bmon]   )) && alias bwiface='bmon'

# quick speed test
speed() { curl -fsS https://raw.githubusercontent.com/sivel/speedtest-cli/master/speedtest.py | python3 -; }

# --- ssh -------------------------------------------------------------------
alias sshconf='$EDITOR ~/.ssh/config'
alias sshkeys='ssh-add -l'
alias sshfp='ssh-keygen -lf'
# list hosts defined in ~/.ssh/config, pick one with fzf

s() {
  local h
  h=$(awk '/^Host / && $2 !~ /\*/ {for(i=2;i<=NF;i++) print $i}' ~/.ssh/config 2>/dev/null | sort -u)
  [[ -z $h ]] && { echo "no hosts in ~/.ssh/config"; return 1; }
  if [[ -n $1 ]]; then ssh "$1"; else ssh "$(echo "$h" | fzf --prompt='ssh ❯ ')"; fi
}
# copy your key to a host
alias sshcopy='ssh-copy-id -i ~/.ssh/id_ed25519.pub'
# tunnel helpers: local forward / dynamic socks proxy
tunnel() { ssh -N -L "${1:?usage: tunnel localport:remotehost:remoteport user@jump}" "${2:?}"; }
socks()  { ssh -N -D "${2:-1080}" "${1:?usage: socks user@host [port]}"; }

# --- misc ------------------------------------------------------------------
alias wifi='nmcli device wifi list'
alias wifiup='nmcli device wifi connect'
alias netrestart='sudo systemctl restart NetworkManager'
# CIDR math
cidr() { (( $+commands[ipcalc] )) && ipcalc "$1" || python3 -c "import ipaddress,sys;n=ipaddress.ip_network(sys.argv[1],strict=False);print(f'network  {n.network_address}\nbroadcast {n.broadcast_address}\nnetmask  {n.netmask}\nhosts    {n.num_addresses}')" "$1"; }
# url encode/decode
urlenc() { python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$1"; }
urldec() { python3 -c 'import sys,urllib.parse;print(urllib.parse.unquote(sys.argv[1]))' "$1"; }
