# SYNTHARCH - dotfiles

![GitHub last commit](https://img.shields.io/github/last-commit/SYN606/dotfiles/ubuntu?style=for-the-badge)
![Ubuntu](https://img.shields.io/badge/Ubuntu-20.04%2B%20%7C%20LTS-orange?style=for-the-badge&logo=ubuntu&logoColor=white)
![Fish Shell](https://img.shields.io/badge/shell-fish-blue?style=for-the-badge&logo=fish)
![ShellCheck](https://img.shields.io/badge/lint-shellcheck-brightgreen?style=for-the-badge&logo=gnu-bash)
![Neovim Config](https://img.shields.io/badge/Neovim-NvChad-blueviolet?style=for-the-badge&logo=neovim&logoColor=green)
![Usecase](https://img.shields.io/badge/Usecase-Server%20%26%20Personal-blue?style=for-the-badge&logo=linux&logoColor=white)

⚙️ A modular dotfiles & setup script for Ubuntu & Debian Linux — crafted for both penetration testing and personal use.

---
🐟 Note: This setup is for fish shell config so make sure you're comfortable using fish shell.

---

This repository contains configuration files (dotfiles) and a setup script tailored for a powerful and lightweight Ubuntu (20.04, 22.04, 24.04, and newer) and Debian Linux environment. Whether you're building a system for **pentesting**, **development**, or **daily use**, SynthArch gets you up and running fast with:

- ⚡ Fast Fish Shell setup
- 🧠 Neovim (NvChad) as IDE
- 🚀 Modern runtimes & package managers (`uv` for Python, `bun` for JS/TS)
- 🧰 TUI tools like `btop`, `eza`, `bat`, `ugrep`
- 🕵️ Security-friendly packages
- 🎯 Clean scripting with modular prompts

Contents
--------

- **.config/**: Contains configuration files for Fish, Fastfetch, and Starship.
- **script.sh**: A shell script to automate the setup and configuration process.

Usage
-----

1. **Clone the Repository**:

    git clone https://github.com/SYN606/syntharch-dotfiles.git -b ubuntu

2. **Navigate to the Directory**:

    cd syntharch-dotfiles

3. **Make the Script Executable**:

    chmod +x script.sh

4. **Run the Script**:

    bash script.sh

   Optional flags:
   - `-y`, `--yes` — Non-interactive mode (accept defaults, skip prompts)
   - `--skip-update` — Skip `apt-get update` and `apt-get upgrade`
   - `-h`, `--help` — Show usage information

Customization
-------------

Feel free to modify the configurations to suit your preferences. It's advisable to back up existing configuration files before replacing them.

Contributing
------------

Contributions are welcome! If you have improvements or suggestions, please fork the repository and submit a pull request.

![Credits](https://img.shields.io/badge/Credits-Ubuntu%20%7C%20NvChad%20%7C%20FOSS-orange?logo=ubuntu&logoColor=white&style=flat-square)
