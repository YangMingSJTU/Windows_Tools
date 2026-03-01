class ContextMenuManager {
    constructor() {
        this.currentContext = 'AllFiles';
        this.menuItems = {};
        this.pendingChanges = [];
        this.itemToDelete = null;

        this.init();
    }

    async init() {
        this.bindEvents();
        await this.loadMenuItems();
        this.renderMenuItems();
    }

    bindEvents() {
        // Tab switching
        document.querySelectorAll('.tab-btn').forEach(btn => {
            btn.addEventListener('click', (e) => {
                this.switchContext(e.target.dataset.context);
            });
        });

        // Add item form
        document.getElementById('addItemForm').addEventListener('submit', (e) => {
            e.preventDefault();
            this.addMenuItem();
        });

        // Action buttons
        document.getElementById('dryRunBtn').addEventListener('click', () => this.dryRun());
        document.getElementById('applyBtn').addEventListener('click', () => this.applyChanges());
        document.getElementById('rollbackBtn').addEventListener('click', () => this.showRollbackModal());

        // Modal buttons
        document.getElementById('cancelRollbackBtn').addEventListener('click', () => this.hideRollbackModal());
        document.getElementById('confirmDeleteBtn').addEventListener('click', () => this.confirmDelete());
        document.getElementById('cancelDeleteBtn').addEventListener('click', () => this.hideDeleteModal());
        document.getElementById('closePreviewBtn').addEventListener('click', () => this.hidePreview());
    }

    switchContext(context) {
        this.currentContext = context;

        // Update tab buttons
        document.querySelectorAll('.tab-btn').forEach(btn => {
            btn.classList.toggle('active', btn.dataset.context === context);
        });

        this.renderMenuItems();
    }

    async loadMenuItems() {
        try {
            const response = await fetch('/api/menu/items');
            const data = await response.json();

            if (data.success) {
                this.menuItems = data.data;
            } else {
                this.showError('Failed to load menu items: ' + data.error);
            }
        } catch (error) {
            this.showError('Failed to load menu items: ' + error.message);
        }
    }

    renderMenuItems() {
        const container = document.getElementById('menuItemsList');
        const items = this.menuItems[this.currentContext] || [];

        if (items.length === 0) {
            container.innerHTML = '<div class="empty-state">No menu items found</div>';
            return;
        }

        container.innerHTML = items.map(item => this.renderMenuItem(item)).join('');

        // Enable drag and drop
        this.enableDragAndDrop();
    }

    renderMenuItem(item) {
        const isSystem = item.IsSystemItem;
        const systemClass = isSystem ? 'system-item' : '';
        const systemBadge = isSystem ? '<span class="menu-item-badge">SYSTEM</span>' : '';

        return `
            <div class="menu-item ${systemClass}" data-key="${item.KeyName}" data-path="${item.RegistryPath}">
                <span class="drag-handle">⋮⋮</span>
                <div class="menu-item-content">
                    <div class="menu-item-name">${this.escapeHtml(item.DisplayName)} ${systemBadge}</div>
                    <div class="menu-item-command">${this.escapeHtml(item.Command || 'No command')}</div>
                </div>
                <div class="menu-item-actions">
                    <button class="icon-btn" onclick="app.deleteMenuItem('${item.RegistryPath}', '${this.escapeHtml(item.DisplayName)}')" ${isSystem ? 'disabled' : ''}>🗑️</button>
                </div>
            </div>
        `;
    }

    enableDragAndDrop() {
        const items = document.querySelectorAll('.menu-item:not(.system-item)');
        let draggedItem = null;

        items.forEach(item => {
            item.setAttribute('draggable', 'true');

            item.addEventListener('dragstart', (e) => {
                draggedItem = item;
                item.style.opacity = '0.5';
            });

            item.addEventListener('dragend', (e) => {
                item.style.opacity = '1';
            });

            item.addEventListener('dragover', (e) => {
                e.preventDefault();
                const afterElement = this.getDragAfterElement(e.clientY);
                const container = document.getElementById('menuItemsList');

                if (afterElement == null) {
                    container.appendChild(draggedItem);
                } else {
                    container.insertBefore(draggedItem, afterElement);
                }
            });
        });
    }

    getDragAfterElement(y) {
        const draggableElements = [...document.querySelectorAll('.menu-item:not(.dragging)')];

        return draggableElements.reduce((closest, child) => {
            const box = child.getBoundingClientRect();
            const offset = y - box.top - box.height / 2;

            if (offset < 0 && offset > closest.offset) {
                return { offset: offset, element: child };
            } else {
                return closest;
            }
        }, { offset: Number.NEGATIVE_INFINITY }).element;
    }

    async addMenuItem() {
        const displayName = document.getElementById('displayName').value.trim();
        const command = document.getElementById('command').value.trim();
        const icon = document.getElementById('icon').value.trim();
        const position = document.getElementById('position').value;
        const extended = document.getElementById('extended').checked;

        if (!displayName || !command) {
            alert('Display name and command are required');
            return;
        }

        const data = {
            context: this.currentContext,
            displayName,
            command,
            icon: icon || null,
            position: position ? parseInt(position) : null,
            extended
        };

        try {
            const response = await fetch('/api/menu/item/add', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(data)
            });

            const result = await response.json();

            if (result.success) {
                alert('Menu item added successfully!\nBackup ID: ' + result.data.backupId);
                document.getElementById('addItemForm').reset();
                await this.loadMenuItems();
                this.renderMenuItems();
            } else {
                this.showError('Failed to add menu item: ' + result.error);
            }
        } catch (error) {
            this.showError('Failed to add menu item: ' + error.message);
        }
    }

    deleteMenuItem(registryPath, displayName) {
        this.itemToDelete = { registryPath, displayName };
        document.getElementById('deleteMessage').textContent = `Are you sure you want to delete "${displayName}"?`;
        document.getElementById('deleteModal').style.display = 'flex';
    }

    async confirmDelete() {
        if (!this.itemToDelete) return;

        try {
            const response = await fetch('/api/menu/item/delete', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ registryPath: this.itemToDelete.registryPath })
            });

            const result = await response.json();

            if (result.success) {
                alert('Menu item deleted successfully!\nBackup ID: ' + result.data.backupId);
                await this.loadMenuItems();
                this.renderMenuItems();
            } else {
                this.showError('Failed to delete menu item: ' + result.error);
            }
        } catch (error) {
            this.showError('Failed to delete menu item: ' + error.message);
        } finally {
            this.hideDeleteModal();
        }
    }

    async dryRun() {
        const order = this.getCurrentOrder();

        const config = {
            changes: [{
                action: 'reorder',
                context: this.currentContext,
                order
            }]
        };

        try {
            const response = await fetch('/api/menu/apply?dryRun=true', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(config)
            });

            const result = await response.json();

            if (result.success) {
                this.showPreview(result.data);
            } else {
                this.showError('Dry run failed: ' + result.error);
            }
        } catch (error) {
            this.showError('Dry run failed: ' + error.message);
        }
    }

    async applyChanges() {
        const order = this.getCurrentOrder();

        const config = {
            changes: [{
                action: 'reorder',
                context: this.currentContext,
                order
            }]
        };

        if (!confirm('Apply changes to context menu?')) {
            return;
        }

        try {
            const response = await fetch('/api/menu/apply?dryRun=false', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(config)
            });

            const result = await response.json();

            if (result.success) {
                alert(`Changes applied successfully!\nBackup ID: ${result.data.BackupId}\nApplied: ${result.data.Applied} changes`);
                await this.loadMenuItems();
                this.renderMenuItems();
            } else {
                this.showError('Failed to apply changes: ' + result.error);
            }
        } catch (error) {
            this.showError('Failed to apply changes: ' + error.message);
        }
    }

    getCurrentOrder() {
        const items = document.querySelectorAll('.menu-item');
        return Array.from(items).map(item => item.dataset.key);
    }

    async showRollbackModal() {
        try {
            const response = await fetch('/api/menu/backups');
            const data = await response.json();

            if (data.success) {
                const backups = data.data.backups;
                const container = document.getElementById('backupsList');

                if (backups.length === 0) {
                    container.innerHTML = '<div class="empty-state">No backups available</div>';
                } else {
                    container.innerHTML = backups.map(backup => `
                        <div class="backup-item" onclick="app.rollback('${backup.BackupId}')">
                            <div class="backup-item-id">${backup.BackupId}</div>
                            <div class="backup-item-time">${new Date(backup.Timestamp).toLocaleString()}</div>
                        </div>
                    `).join('');
                }

                document.getElementById('rollbackModal').style.display = 'flex';
            } else {
                this.showError('Failed to load backups: ' + data.error);
            }
        } catch (error) {
            this.showError('Failed to load backups: ' + error.message);
        }
    }

    async rollback(backupId) {
        if (!confirm(`Restore backup ${backupId}?`)) {
            return;
        }

        try {
            const response = await fetch('/api/menu/rollback', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ backupId })
            });

            const result = await response.json();

            if (result.success) {
                alert(`Rollback successful!\nRestored ${result.data.FilesRestored} registry files`);
                await this.loadMenuItems();
                this.renderMenuItems();
                this.hideRollbackModal();
            } else {
                this.showError('Rollback failed: ' + result.error);
            }
        } catch (error) {
            this.showError('Rollback failed: ' + error.message);
        }
    }

    showPreview(data) {
        const content = JSON.stringify(data, null, 2);
        document.getElementById('previewContent').textContent = content;
        document.getElementById('previewPanel').style.display = 'block';
    }

    hidePreview() {
        document.getElementById('previewPanel').style.display = 'none';
    }

    hideRollbackModal() {
        document.getElementById('rollbackModal').style.display = 'none';
    }

    hideDeleteModal() {
        document.getElementById('deleteModal').style.display = 'none';
        this.itemToDelete = null;
    }

    showError(message) {
        alert('Error: ' + message);
    }

    escapeHtml(text) {
        const div = document.createElement('div');
        div.textContent = text;
        return div.innerHTML;
    }
}

// Initialize app
const app = new ContextMenuManager();