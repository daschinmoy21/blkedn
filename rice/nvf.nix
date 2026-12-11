{
  inputs,
  lib,
  pkgs,
  ...
}: let
  agentPackages = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  # Runtime dependencies omitted by nvf's pinned Avante package.
  mega-logging = pkgs.vimUtils.buildVimPlugin {
    pname = "mega.logging";
    version = "1.1.6";
    src = pkgs.fetchFromGitHub {
      owner = "ColinKennedy";
      repo = "mega.logging";
      rev = "194ad8c300186e73c3eb1ebeb3ede42eb219be3b";
      hash = "sha256-hV7uJyu0XszGLOvcRcDNDE9P6d8GTxBX+la1lQVxx2s=";
    };
  };
  mega-cmdparse = pkgs.vimUtils.buildVimPlugin {
    pname = "mega.cmdparse";
    version = "1.2.1";
    src = pkgs.fetchFromGitHub {
      owner = "ColinKennedy";
      repo = "mega.cmdparse";
      rev = "6eafaaec19e8c99717f099df8542a0275be258d6";
      hash = "sha256-CwsAxuRnhrGqzmWfPEW0ZX4ohWZ7bNpCYbKYCpDLw60=";
    };
    dependencies = [mega-logging];
  };
in {
  imports = [inputs.nvf.homeManagerModules.default];

  home.packages = [
    agentPackages.codex-acp
    agentPackages.claude-agent-acp
  ];

  programs.nvf = {
    enable = true;

    settings.vim = {
      vimAlias = true;
      viAlias = true;
      withNodeJs = true;
      lineNumberMode = "number";
      enableLuaLoader = true;
      preventJunkFiles = true;
      # Kill netrw early so neo-tree can own directory buffers (no race / Invalid window id)
      globals = {
        loaded_netrw = 1;
        loaded_netrwPlugin = 1;
      };
      options = {
        tabstop = 4;
        shiftwidth = 2;
        wrap = false;
      };

      clipboard = {
        enable = true;
        registers = "unnamedplus";
        providers = {
          wl-copy = {
            enable = true;
          };
          xsel = {
            enable = true;
          };
        };
      };

      diagnostics = {
        enable = true;
        config = {
          virtual_lines = {
            enable = true;
          };
          underline = true;
        };
      };

      keymaps = [
        {
          key = "jk";
          mode = ["i"];
          action = "<ESC>";
          desc = "Exit insert mode";
        }
        {
          key = "<leader>nh";
          mode = ["n"];
          action = ":nohl<CR>";
          desc = "Clear search highlights";
        }
        {
          key = "<leader>ff";
          mode = ["n"];
          action = "<cmd>Telescope find_files<cr>";
          desc = "Search files by name";
        }
        {
          key = "<leader>lg";
          mode = ["n"];
          action = "<cmd>Telescope live_grep<cr>";
          desc = "Search files by contents";
        }
        {
          key = "<leader>fe";
          mode = ["n"];
          action = "<cmd>Neotree toggle<cr>";
          desc = "File browser toggle";
        }
        {
          key = "<leader>e";
          mode = ["n"];
          action = "<cmd>Neotree toggle<cr>";
          desc = "File browser toggle";
        }
        {
          key = "<C-h>";
          mode = ["i"];
          action = "<Left>";
          desc = "Move left in insert mode";
        }
        {
          key = "<C-j>";
          mode = ["i"];
          action = "<Down>";
          desc = "Move down in insert mode";
        }
        {
          key = "<C-k>";
          mode = ["i"];
          action = "<Up>";
          desc = "Move up in insert mode";
        }
        {
          key = "<C-l>";
          mode = ["i"];
          action = "<Right>";
          desc = "Move right in insert mode";
        }
        {
          key = "<leader>dj";
          mode = ["n"];
          action = "<cmd>Lspsaga diagnostic_jump_next<CR>";
          desc = "Go to next diagnostic";
        }
        {
          key = "<leader>dk";
          mode = ["n"];
          action = "<cmd>Lspsaga diagnostic_jump_prev<CR>";
          desc = "Go to previous diagnostic";
        }
        {
          key = "<leader>dl";
          mode = ["n"];
          action = "<cmd>Lspsaga show_line_diagnostics<CR>";
          desc = "Show diagnostic details";
        }
        {
          key = "<leader>dt";
          mode = ["n"];
          action = "<cmd>Trouble diagnostics toggle<cr>";
          desc = "Toggle diagnostics list";
        }
        {
          key = "<leader>td";
          mode = ["n"];
          action = ":lua vim.diagnostic.enable(not vim.diagnostic.is_enabled())<CR>";
          desc = "Toggle LSP diagnostics";
        }
        {
          key = "<leader>t";
          mode = ["n"];
          action = "<cmd>ToggleTerm<CR>";
          desc = "Toggle terminal";
        }
        {
          key = "<leader>mp";
          mode = ["n"];
          action = ":MarkdownPreview<CR>";
          desc = "Toggle Markdown Preview";
        }
        {
          key = "<C-h>";
          mode = ["n"];
          action = "<C-w>h";
          desc = "Move to left window";
        }
        {
          key = "<C-j>";
          mode = ["n"];
          action = "<C-w>j";
          desc = "Move to lower window";
        }
        {
          key = "<C-k>";
          mode = ["n"];
          action = "<C-w>k";
          desc = "Move to upper window";
        }
        {
          key = "<C-l>";
          mode = ["n"];
          action = "<C-w>l";
          desc = "Move to right window";
        }
        {
          key = "<S-h>";
          mode = ["n"];
          action = ":bprev<CR>";
          desc = "Previous buffer";
        }
        {
          key = "<S-l>";
          mode = ["n"];
          action = ":bnext<CR>";
          desc = "Next buffer";
        }
      ];

      telescope = {
        enable = true;
      };

      assistant.avante-nvim = {
        enable = true;
        setupOpts.provider = "codex";
        setupOpts.acp_providers = {
          codex.command = "${agentPackages.codex-acp}/bin/codex-acp";
          claude-code = {
            command = "${agentPackages.claude-agent-acp}/bin/claude-agent-acp";
            # Use the Nix-packaged backend instead of a downloaded CLI binary.
            env = {
              CLAUDE_CODE_EXECUTABLE = "${agentPackages.claude-code}/bin/claude";
              ACP_PATH_TO_CLAUDE_CODE_EXECUTABLE = "${agentPackages.claude-code}/bin/claude";
            };
          };
        };
      };

      # nvf now loads nixpkgs' avante-nvim directly as a lazy plugin, so patch it here.
      lazy.plugins."avante.nvim".package = lib.mkForce (pkgs.vimPlugins.avante-nvim.overrideAttrs (old: {
        dependencies = (old.dependencies or []) ++ [mega-cmdparse];
        # <leader>ae with ACP agents: never wipe the selection. The empty-prompt fix
        # (avante-acp-edit-empty-prompt.patch, upstream PR #3218) is in nixpkgs' avante now.
        patches =
          (old.patches or [])
          ++ [
            ./avante-edit-keep-selection.patch
          ];
      }));

      spellcheck = {
        enable = true;
        languages = ["en"];
        # Dirtytalk "programming" wordlist prompts Download? on every open if
        # the spellfile is missing; disable to avoid the interactive popup.
        programmingWordlist = {
          enable = false;
        };
      };

      lsp = {
        enable = true;
        formatOnSave = true;
        # Tailwind classes in heex/tsx/css (Phoenix + React); only attaches
        # when a tailwind config / dep is found in the project
        presets.tailwindcss-language-server.enable = true;
        lspkind = {
          enable = false;
        };
        lightbulb = {
          enable = false; #even with this disabled enabling lspaga sets lightbulb on
        };
        lspsaga = {
          enable = false; #when enabled getting annoying lightbulb
        };
        trouble = {
          enable = true;
        };
        lspSignature = {
          enable = false;
        };
        otter-nvim = {
          enable = false;
        };
        nvim-docs-view = {
          enable = false;
        };
      };

      languages = {
        enableFormat = true;
        enableTreesitter = true;
        enableExtraDiagnostics = true;
        nix = {
          enable = true;
          lsp = {
            servers = ["nil"];
          };
        };
        clang = {
          enable = true;
          # ponytail: cpplint tests fail on py3.14; disable extra diagnostics
          extraDiagnostics.enable = false;
        };
        zig = {
          enable = true;
        };
        python = {
          enable = true;
        };
        markdown = {
          enable = true;
        };
        typescript = {
          enable = true;
          lsp = {
            enable = true;
          };
          format.type = ["prettier"];
          extensions.ts-error-translator = {
            enable = true;
          };
        };
        # React (.tsx/.jsx) — nvf splits these out of the typescript module
        tsx = {
          enable = true;
          lsp.servers = ["typescript-language-server" "emmet-ls"];
          format.type = ["prettier"];
        };
        # Phoenix: elixir-ls + elixir/heex/eex treesitter
        elixir = {
          enable = true;
        };
        json = {
          enable = true;
        };
        toml = {
          enable = true;
        };
        html = {
          enable = true;
        };
        lua = {
          enable = true;
        };
        css = {
          enable = true;
          format.type = ["prettier"];
        };
        typst = {
          enable = true;
        };
        rust = {
          enable = true;
          extensions.crates-nvim = {
            enable = true;
          };
        };
        go = {
          enable = true;
          lsp.enable = true;
        };
      };

      visuals = {
        nvim-web-devicons = {
          enable = true;
        };
        nvim-cursorline = {
          enable = true;
        };
        cinnamon-nvim = {
          enable = true;
        };
        fidget-nvim = {
          enable = true;
        };
        highlight-undo = {
          enable = true;
        };
        indent-blankline = {
          enable = true;
        };
        rainbow-delimiters = {
          enable = true;
        };
      };
      statusline.lualine = {
        enable = true;
        setupOpts.options.theme = "base16";
      };

      autopairs = {
        nvim-autopairs = {
          enable = true;
        };
      };

      autocomplete = {
        nvim-cmp = {
          enable = false;
        };
        blink-cmp = {
          enable = true;
          friendly-snippets.enable = true;
          setupOpts = {
            completion.documentation.auto_show_delay_ms = 50;
          };
        };
      };

      snippets = {
        luasnip = {
          enable = true;
        };
      };

      tabline = {
        nvimBufferline = {
          enable = true;
        };
      };

      treesitter = {
        enable = true;
        highlight.enable = true;
        context = {
          enable = false;
        };
      };

      # base16-ayu-dark (tinted-theming); nvf theme name is "base16" + palette
      theme = {
        enable = true;
        name = "base16";
        base16-colors = {
          base00 = "#0b0e14"; # Background
          base01 = "#131721"; # Lighter Background
          base02 = "#202229"; # Selection Background
          base03 = "#3e4b59"; # Comments
          base04 = "#bfbdb6"; # Dark Foreground
          base05 = "#e6e1cf"; # Foreground
          base06 = "#ece8db"; # Light Foreground
          base07 = "#f2f0e7"; # Light Background
          base08 = "#f07178"; # Red
          base09 = "#ff8f40"; # Orange
          base0A = "#ffb454"; # Yellow
          base0B = "#aad94c"; # Green
          base0C = "#95e6cb"; # Aqua
          base0D = "#59c2ff"; # Blue
          base0E = "#d2a6ff"; # Purple
          base0F = "#e6b450"; # Brown / accent
        };
      };

      binds = {
        whichKey = {
          enable = true;
        };
        cheatsheet = {
          enable = true;
        };
      };

      git = {
        enable = true;
        gitsigns = {
          enable = true;
          codeActions = {
            enable = false;
          };
        };
      };

      projects = {
        project-nvim = {
          enable = true;
        };
      };

      dashboard = {
        dashboard-nvim = {
          enable = true;
        };
        alpha = {
          enable = false;
        };
      };

      filetree = {
        neo-tree = {
          enable = true;
          setupOpts = {
            filesystem = {
              # netrw is disabled via vim.globals above; open dirs with neo-tree
              hijack_netrw_behavior = "open_current";
            };
          };
        };
      };

      notify = {
        nvim-notify = {
          enable = true;
        };
      };

      utility = {
        preview.markdownPreview = {
          enable = true;
        };
        ccc = {
          enable = false;
        };
        icon-picker = {
          enable = true;
        };
        surround = {
          enable = true;
        };
        diffview-nvim = {
          enable = true;
        };
        motion = {
          hop = {
            enable = true;
          };
          leap = {
            enable = true;
          };
          precognition = {
            enable = false;
          };
        };
        images = {
          image-nvim = {
            enable = false;
          };
        };
      };

      ui = {
        borders = {
          enable = true;
        };
        noice = {
          enable = true;
        };
        colorizer = {
          enable = true;
        };
        illuminate = {
          enable = true;
        };

        smartcolumn = {
          enable = true;
        };
        fastaction = {
          enable = true;
        };
      };

      terminal = {
        toggleterm = {
          enable = true;
          lazygit = {
            enable = true;
          };
        };
      };

      session = {
        nvim-session-manager = {
          enable = false;
        };
      };
      comments = {
        comment-nvim.enable = true;
      };

      # Comment.nvim (unmaintained) expects get_parser to throw when a buffer
      # has no treesitter parser; nvim 0.12 returns nil instead, so gc/gcc
      # failed with "[Comment.nvim] nil". Fall back to the filetype table.
      luaConfigRC.comment-nvim-no-parser = ''
        local ok, cft = pcall(require, "Comment.ft")
        if ok then
          local calculate = cft.calculate
          cft.calculate = function(ctx)
            if not vim.treesitter.get_parser(0, nil, { error = false }) then
              return cft.get(vim.bo.filetype, ctx.ctype)
            end
            return calculate(ctx)
          end
        end
      '';

      extraPlugins = with pkgs.vimPlugins; {
        leetcode = {
          package = leetcode-nvim;
          setup = "require('leetcode').setup({})";
        };
        nui = {
          package = nui-nvim;
        };
      };
    };
  };
}
