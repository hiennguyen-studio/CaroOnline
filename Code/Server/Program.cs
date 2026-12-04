using System;
using System.Windows.Forms;

namespace CaroOnline.Server
{
    internal static class Program
    {
        [STAThread]
        static void Main()
        {
            ApplicationConfiguration.Initialize();

            FormServer form;
            try
            {
                form = new FormServer();
            }
            catch (InvalidDataException ex)
            {
                MessageBox.Show(ex.Message, "Lỗi cấu hình", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return;
            }

            Application.Run(form);
        }
    }
}