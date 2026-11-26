return {
	"nvim-lualine/lualine.nvim",
	config = function ()
		require('lualine').setup({
			options = {
			theme = 'tokyonight'
			},
			sections = {
				-- Show the Apple glyph for unix line endings instead of the
				-- default Linux one (macOS files are unix too).
				lualine_x = {
					'encoding',
					{ 'fileformat', symbols = { unix = '', dos = '', mac = '' } },
					'filetype',
				},
			}
		})
	end
}
